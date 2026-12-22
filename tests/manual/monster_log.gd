extends RefCounted
## For monsters_smoke.gd, on every peer: logs each monster this peer has and
## every state it enters, and every player's health; on the host also what
## the pack decides and what the minds cost. Positions are canonical, times
## on the session clock (s).
##
## Lines, by event:
## - spawn monster= kind= den= health=, despawn monster=: EventBus.
## - state monster= state= started_at= aux= param= late=: each state as this
##   peer enters it (Monster.state_entered: on the host as it is set, on a
##   client once its view reaches the start, `late` s after it).
## - voice sound=: a monster's call, breath in before an attack, or first
##   paw, as this peer hears it made (EventBus.noise_made).
## - health peer= hp=: player_health_changed.
## - entry joiner= monster= health= state= started_at=: on the host, every
##   monster it has just as a peer joins, which the joiner's catch-up carries.
## - token, windup_start monster= peer= at=; token_released monster= peer=
##   at= used=: the host's den coordinators (PackCoordinator's signals).
## - struck monster= zone= amount= by= state= into=: on the host, each blow
##   on a monster, in the state it was in and how far into it (s).
## - spacing hunting= min=: on the host at SAMPLE_HZ, the least distance
##   across the ground between two monsters both in HUNT, m (-1 with fewer
##   than two hunting); where: the same moment, each monster's place.
## - ai ticks= ms= monsters=: on the host, once a second, the mean time its
##   minds took a physics tick (MonsterBrain.think_usec) over that second,
##   and ai_total ticks= ms= for every tick since the first monster came.

const SAMPLE_HZ: float = 2.0
const MICROSECONDS_PER_MILLISECOND: float = 1000.0
const LOG_SECONDS: float = 1.0
const VOICES: Array[StringName] = [&"ashmaw_howl", &"ashmaw_inhale", &"ashmaw_hiss"]
const STEP: StringName = &"ashmaw_step"

## Prints one smoke log line: (event: String, details: String).
var _log: Callable
var _packs: MonsterPacks
## Coordinators already listened to.
var _coordinators: Array[PackCoordinator] = []
var _sample_left: float = 0.0
var _window_left: float = LOG_SECONDS
var _window_ticks: int = 0
var _window_from: int = 0
var _total_ticks: int = 0
var _total_from: int = -1
var _stepped: bool = false


func _init(log_line: Callable, packs: MonsterPacks) -> void:
	_log = log_line
	_packs = packs
	packs.child_entered_tree.connect(_on_child_entered)
	EventBus.enemy_spawned.connect(_on_spawned)
	EventBus.enemy_despawned.connect(func(id: int) -> void: _log.call("despawn", "monster=%d" % id))
	EventBus.player_health_changed.connect(_on_health_changed)
	EventBus.player_joined.connect(_on_player_joined)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.noise_made.connect(_on_noise_made)


## Once a physics tick of `delta` s.
func step(delta: float) -> void:
	if not NetManager.is_host() or _packs.minds == null:
		return
	for den: int in _packs.get_dens().size():
		_listen(_packs.minds.coordinator_for(den))
	var monsters: Array[Monster] = Combat.enemies.get_monsters()
	if monsters.is_empty() and _total_from < 0:
		return
	if _total_from < 0:
		_total_from = MonsterBrain.think_usec
		_window_from = _total_from
	_total_ticks += 1
	_window_ticks += 1
	_window_left -= delta
	if _window_left <= 0.0:
		_window_left += LOG_SECONDS
		_log.call("ai", "ticks=%d ms=%.4f monsters=%d" % [
			_window_ticks, _mean_ms(_window_from, _window_ticks), monsters.size()
		])
		_window_from = MonsterBrain.think_usec
		_window_ticks = 0
	_sample_left -= delta
	if _sample_left <= 0.0:
		_sample_left += 1.0 / SAMPLE_HZ
		_sample(monsters)


## The mean over every tick since the first monster came; the host logs it
## as it leaves.
func log_total() -> void:
	if _total_ticks > 0:
		var mean: float = _mean_ms(_total_from, _total_ticks)
		_log.call("ai_total", "ticks=%d ms=%.4f" % [_total_ticks, mean])


func _mean_ms(from_usec: int, ticks: int) -> float:
	var spent: float = float(MonsterBrain.think_usec - from_usec)
	return spent / maxf(ticks, 1) / MICROSECONDS_PER_MILLISECOND


func _sample(monsters: Array[Monster]) -> void:
	var hunting: Array[Vector3] = []
	var places: String = ""
	for monster: Monster in monsters:
		var at: Vector3 = monster.get_world_position()
		places += " m%d=%s,%.2f,%.2f" % [
			monster.get_target_id(), _state_name(monster.state), at.x, at.z
		]
		if monster.state == MonsterStateId.Id.HUNT:
			hunting.append(at)
	var least: float = -1.0
	for a: int in hunting.size():
		for b: int in range(a + 1, hunting.size()):
			var gap: Vector3 = hunting[a] - hunting[b]
			var apart: float = Vector2(gap.x, gap.z).length()
			if least < 0.0 or apart < least:
				least = apart
	_log.call("spacing", "hunting=%d min=%.3f" % [hunting.size(), least])
	_log.call("where", places.strip_edges())


func _listen(coordinator: PackCoordinator) -> void:
	if _coordinators.has(coordinator):
		return
	_coordinators.append(coordinator)
	coordinator.token_granted.connect(_on_token.bind("token"))
	coordinator.windup_started.connect(_on_token.bind("windup_start"))
	coordinator.token_released.connect(_on_released)


func _on_token(id: int, peer: int, at: float, event: String) -> void:
	_log.call(event, "monster=%d peer=%d at=%.4f" % [id, peer, at])


func _on_released(id: int, peer: int, at: float, used: bool) -> void:
	_log.call("token_released", "monster=%d peer=%d at=%.4f used=%s" % [id, peer, at, used])


func _on_child_entered(node: Node) -> void:
	var monster: Monster = node as Monster
	if monster != null:
		monster.state_entered.connect(_on_state_entered.bind(monster))


func _on_state_entered(
	state: int, started_at: float, param: Vector3, aux: int, late_by: float, monster: Monster
) -> void:
	var id: int = monster.get_target_id()
	_log.call("state", (
		"monster=%d state=%s started_at=%.4f aux=%d param=%.2f,%.2f,%.2f late=%.4f"
		% [id, _state_name(state), started_at, aux, param.x, param.y, param.z, late_by]
	))


func _on_spawned(id: int, kind: StringName, _at: Vector3) -> void:
	var monster: Monster = Combat.enemies.get_monster(id)
	var health: float = monster.damageable.health if monster != null else NAN
	var den: int = monster.den_index if monster != null else -1
	_log.call("spawn", "monster=%d kind=%s den=%d health=%.1f" % [id, kind, den, health])


func _on_noise_made(sound: SoundSet, _at: Vector3, _loudness: float, _maker: int) -> void:
	if sound.id == STEP and not _stepped:
		_stepped = true
		_log.call("voice", "sound=%s" % sound.id)
	elif VOICES.has(sound.id):
		_log.call("voice", "sound=%s" % sound.id)


func _on_health_changed(peer_id: int, health: float, _max_health: float) -> void:
	_log.call("health", "peer=%d hp=%.1f" % [peer_id, health])


func _on_player_joined(peer_id: int) -> void:
	if not NetManager.is_host() or peer_id == NetManager.local_peer_id():
		return
	for monster: Monster in Combat.enemies.get_monsters():
		_log.call("entry", "joiner=%d monster=%d health=%.1f state=%s started_at=%.4f" % [
			peer_id, monster.get_target_id(), monster.damageable.health,
			_state_name(monster.state), monster.state_started_at,
		])


func _on_damage_dealt(target_id: int, amount: float, zone: StringName, by: int) -> void:
	var monster: Monster = Combat.enemies.get_monster(target_id)
	if monster == null or not NetManager.is_host():
		return
	var into: float = Combat.lag_compensation.stamp() - monster.state_started_at
	_log.call("struck", "monster=%d zone=%s amount=%.1f by=%d state=%s into=%.4f" % [
		target_id, zone, amount, by, _state_name(monster.state), into
	])


static func _state_name(state: int) -> String:
	var names: Array = MonsterStateId.Id.keys()
	return names[state] if state >= 0 and state < names.size() else str(state)
