extends RefCounted
## For health_smoke.gd, on every peer: logs each health event this peer
## raises (EventBus), each player sound it hears, and how another peer's
## player is drawn when it respawns. Positions are canonical, times are on
## the session clock and health is in whole hp.
##
## Lines, by event:
## - condition peer= from= to= timer= health=: player_condition_changed.
##   `from` is NONE when this peer had not heard of that player since its
##   session started (a joiner's catch-up, or a newcomer).
## - hurt peer= amount= kind=; downed, revived and died peer=; respawned
##   peer= x= z=; revive target= reviver= started= ends= (reviver 0: the
##   revive stopped).
## - noise set= maker=: each player_* sound made.
## - placed x= z=: where this peer's own player stands once it has respawned.
## - jump peer= distance=: another peer's player drawn more than
##   JUMP_DISTANCE from where it was drawn the frame before, watched from its
##   death until WATCH_AFTER_RESPAWN after its respawn. Then after_jump peer=
##   steps=: the footfalls it made from FOOTFALL_LOOKBACK before that frame
##   to AFTER_JUMP after it.
## - entry joiner= peer= condition= health= timer= reviver=: on the host,
##   every entry it holds just as a peer joins, which the joiner's catch-up
##   carries.

## m. A sprint covers about 0.1 m between two frames at 60 frames a second;
## a body drawn sliding across a respawn's 5 m or more would still move less
## than this a frame.
const JUMP_DISTANCE: float = 1.0
## s.
const WATCH_AFTER_RESPAWN: float = 3.0
## s.
const AFTER_JUMP: float = 0.3
## A jump is noticed up to a frame after it is drawn, and the drawn frame's
## footfall comes first, s.
const FOOTFALL_LOOKBACK: float = 0.1
const PLAYER_SOUND_PREFIX: String = "player_"
const FOOTFALL_PREFIX: String = "footstep_"
const UNKNOWN: String = "NONE"

## Prints one smoke log line: (event: String, details: String).
var _log: Callable
var _players: PlayerSpawner
## The last condition logged for each peer since the session started.
var _conditions: Dictionary[int, int] = {}
## Watched players: peer id to where it was drawn the frame before.
var _drawn: Dictionary[int, Vector3] = {}
## When to stop watching each, local s; INF until it respawns.
var _watch_until: Dictionary[int, float] = {}
## When each watched player last jumped, local s, until it is reported.
var _jumped_at: Dictionary[int, float] = {}
## When each watched player made its footfalls, local s.
var _footfalls: Dictionary[int, Array] = {}


func _init(log_line: Callable, players: PlayerSpawner) -> void:
	_log = log_line
	_players = players
	EventBus.session_started.connect(_forget_conditions)
	EventBus.player_condition_changed.connect(_on_condition_changed)
	EventBus.player_hurt.connect(_on_hurt)
	EventBus.player_downed.connect(_log_peer.bind("downed"))
	EventBus.player_revived.connect(_log_peer.bind("revived"))
	EventBus.player_died.connect(_on_died)
	EventBus.player_respawned.connect(_on_respawned)
	EventBus.revive_progress_changed.connect(_on_revive_progress_changed)
	EventBus.noise_made.connect(_on_noise_made)


## Call once a drawn frame.
func step() -> void:
	var now: float = NetManager.local_time()
	for peer_id: int in _drawn.keys():
		var player: Player = _players.get_player(peer_id)
		if player == null or now > _watch_until[peer_id]:
			_stop_watching(peer_id)
			continue
		var at: Vector3 = player.get_world_position()
		var moved: float = at.distance_to(_drawn[peer_id])
		_drawn[peer_id] = at
		if moved > JUMP_DISTANCE:
			_jumped_at[peer_id] = now
			_log.call("jump", "peer=%d distance=%.2f" % [peer_id, moved])
	for peer_id: int in _jumped_at.keys():
		if now > _jumped_at[peer_id] + AFTER_JUMP:
			_report_jump(peer_id)


## Logs every entry this peer's PlayerHealth holds, as `joiner_id` joins.
func log_entries(joiner_id: int) -> void:
	for peer_id: int in GameState.get_player_ids():
		var vitals: PlayerVitals = Combat.player_health.get_vitals(peer_id)
		if vitals == null:
			continue
		_log.call("entry", "joiner=%d peer=%d condition=%s health=%d timer=%.3f reviver=%d" % [
			joiner_id, peer_id, _name(vitals.condition), roundi(vitals.health),
			vitals.timer_ends_at, vitals.reviver_peer_id,
		])


func _forget_conditions() -> void:
	_conditions.clear()


func _on_condition_changed(peer_id: int, condition: int, timer_ends_at: float) -> void:
	var before: String = _name(_conditions.get(peer_id, -1))
	_conditions[peer_id] = condition
	_log.call("condition", "peer=%d from=%s to=%s timer=%.3f health=%d" % [
		peer_id, before, _name(condition), timer_ends_at,
		roundi(Combat.player_health.get_health(peer_id)),
	])


func _on_hurt(peer_id: int, amount: float, _source_position: Vector3, kind: StringName) -> void:
	_log.call("hurt", "peer=%d amount=%d kind=%s" % [peer_id, roundi(amount), kind])


func _log_peer(peer_id: int, event: String) -> void:
	_log.call(event, "peer=%d" % peer_id)


## Another peer's dead player lies still until it respawns, so from here any
## jump in where it is drawn is the respawn.
func _on_died(peer_id: int) -> void:
	_log_peer(peer_id, "died")
	var player: Player = _players.get_player(peer_id)
	if player != null and not player.is_local():
		_drawn[peer_id] = player.get_world_position()
		_watch_until[peer_id] = INF
		_footfalls[peer_id] = []


func _on_respawned(peer_id: int, world_position: Vector3) -> void:
	_log.call("respawned", "peer=%d x=%.2f z=%.2f" % [peer_id, world_position.x, world_position.z])
	var player: Player = _players.get_player(peer_id)
	if player != null and player.is_local():
		# Its own peer moves it there in a later handler of this signal.
		_log_placed.call_deferred(player)
	elif _watch_until.has(peer_id):
		_watch_until[peer_id] = NetManager.local_time() + WATCH_AFTER_RESPAWN


func _log_placed(player: Player) -> void:
	if is_instance_valid(player):
		var at: Vector3 = player.get_world_position()
		_log.call("placed", "x=%.2f z=%.2f" % [at.x, at.z])


func _on_revive_progress_changed(
	target_peer_id: int, reviver_peer_id: int, started_at: float, ends_at: float
) -> void:
	_log.call("revive", "target=%d reviver=%d started=%.3f ends=%.3f" % [
		target_peer_id, reviver_peer_id, started_at, ends_at,
	])


func _on_noise_made(sound: SoundSet, _at: Vector3, _loudness: float, maker: int) -> void:
	var id: String = String(sound.id)
	if id.begins_with(PLAYER_SOUND_PREFIX):
		_log.call("noise", "set=%s maker=%d" % [id, maker])
	elif id.begins_with(FOOTFALL_PREFIX) and _footfalls.has(maker):
		_footfalls[maker].append(NetManager.local_time())


func _report_jump(peer_id: int) -> void:
	var jumped_at: float = _jumped_at[peer_id]
	_jumped_at.erase(peer_id)
	var steps: int = 0
	for at: float in _footfalls.get(peer_id, []):
		if at >= jumped_at - FOOTFALL_LOOKBACK and at <= jumped_at + AFTER_JUMP:
			steps += 1
	_log.call("after_jump", "peer=%d steps=%d" % [peer_id, steps])


func _stop_watching(peer_id: int) -> void:
	if _jumped_at.has(peer_id):
		_report_jump(peer_id)
	_drawn.erase(peer_id)
	_watch_until.erase(peer_id)
	_footfalls.erase(peer_id)


static func _name(condition: int) -> String:
	if condition < 0 or condition >= PlayerCondition.Kind.size():
		return UNKNOWN
	return PlayerCondition.Kind.keys()[condition]
