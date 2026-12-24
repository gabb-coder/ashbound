class_name PlayerHealth
extends Node
## Every player's health and condition, keyed by peer id. Lives at
## /root/Combat/PlayerHealth on every peer, under the host's authority. Only
## the host changes it: it takes damage, runs the bleed-out and respawn
## timers and judges revives, then tells every peer, whose VitalsRoster
## raises the sounds and EventBus signals for it in the order it documents.
## A revive's end is sent before any change to its target's condition.
## Players have no Damageable: none of this is a damage_dealt or enemy_killed.
## Offline this peer is the host of its one player. A client starts a
## session with no entries; the host's catch-up and broadcasts fill them.

const ALIVE: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
const DOWNED: PlayerCondition.Kind = PlayerCondition.Kind.DOWNED
const DEAD: PlayerCondition.Kind = PlayerCondition.Kind.DEAD

## The rules and feel values, the same on every peer. Swap them only
## between sessions (a smoke's fast timers).
var settings: PlayerHealthSettings = preload("res://src/player/default_player_health.tres"):
	set(value):
		settings = value
		if _roster != null:
			_roster.settings = value

var _roster: VitalsRoster


func _init() -> void:
	_roster = VitalsRoster.new(settings)


func _ready() -> void:
	EventBus.player_joined.connect(_on_player_joined)
	EventBus.player_left.connect(_on_player_left)
	EventBus.session_started.connect(reset)
	EventBus.session_ended.connect(reset.unbind(1))
	reset()


func _physics_process(_delta: float) -> void:
	advance(NetManager.session_time())


## Host only: hits player `peer_id` for `amount` hp from `source_position`
## (canonical). `kind` names what did it. Returns false, and does nothing,
## unless that player is ALIVE and not protected.
func damage(peer_id: int, amount: float, source_position: Vector3, kind: StringName) -> bool:
	var vitals: PlayerVitals = _roster.get_vitals(peer_id)
	var now: float = NetManager.session_time()
	if not _is_host() or vitals == null or not vitals.accepts(amount, now):
		return false
	var after: PlayerVitals = vitals.copy()
	after.take(amount, now, _roster.anyone_alive(peer_id), settings)
	_apply_player_damage.rpc(
		peer_id, amount, after.health, after.condition, after.timer_ends_at, source_position, kind
	)
	_apply_wipe_rule(now)
	return true


## Host only: gives `peer_id` up to `amount` hp back (PlayerCare.heal). False
## unless they are up and hurt. What still protects them goes on.
func heal(peer_id: int, amount: float) -> bool:
	var vitals: PlayerVitals = _roster.get_vitals(peer_id)
	if not _is_host() or vitals == null or not vitals.may_heal(amount):
		return false
	var after: float = minf(vitals.health + amount, vitals.max_health)
	_set_player_condition.rpc(peer_id, ALIVE, after, vitals.timer_ends_at)
	return true


## Host only: `peer_id`, up, down or dead, comes back whole at `at`,
## canonical (PlayerCare.bring_everyone). Ends any revive they are in.
func bring(peer_id: int, at: Vector3) -> void:
	var vitals: PlayerVitals = _roster.get_vitals(peer_id)
	if not _is_host() or vitals == null:
		return
	_end_revive(peer_id)
	_end_revive(_roster.revive_target_of(peer_id))
	var after: PlayerVitals = vitals.copy()
	after.respawn(NetManager.session_time(), settings)
	_respawn.rpc(peer_id, at, after.health, after.timer_ends_at)


## ALIVE for a player this peer has no entry for.
func get_condition(peer_id: int) -> PlayerCondition.Kind:
	var vitals: PlayerVitals = _roster.get_vitals(peer_id)
	return vitals.condition if vitals != null else ALIVE


## hp; full for a player this peer has no entry for.
func get_health(peer_id: int) -> float:
	var vitals: PlayerVitals = _roster.get_vitals(peer_id)
	return vitals.health if vitals != null else settings.max_health


func is_protected(peer_id: int) -> bool:
	var vitals: PlayerVitals = _roster.get_vitals(peer_id)
	return vitals != null and vitals.is_protected(NetManager.session_time())


## This peer's entry for `peer_id` (timers, revive), or null. For reading.
func get_vitals(peer_id: int) -> PlayerVitals:
	return _roster.get_vitals(peer_id)


## The player `peer_id` is reviving, as this peer knows it; 0 for none.
func revive_target_of(peer_id: int) -> int:
	return _roster.revive_target_of(peer_id)


## The local player starts (`holding`) or stops reviving `target_peer_id`.
## The host judges it; its answer is a revive_progress_changed.
func request_revive(target_peer_id: int, holding: bool) -> void:
	if _is_host():
		_take_revive_request(multiplayer.get_unique_id(), target_peer_id, holding)
	elif multiplayer.get_peers().has(NetManager.HOST_PEER_ID):
		_request_revive.rpc_id(NetManager.HOST_PEER_ID, target_peer_id, holding)


## Everyone ALIVE at full health, afresh: as a session starts or ends, and
## when the scene is replaced (StoryLauncher). Offline that is the one local
## player, hosting the roster, and on a client nobody until the host says.
func reset() -> void:
	var peer_ids: Array[int] = []
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		peer_ids.append(NetManager.local_player_id())
	elif _is_host():
		peer_ids = GameState.get_player_ids()
	_roster.reset(peer_ids)


## Host only: runs every revive check and timer as of `now`, session s.
## Called every physics tick; tests call it with a later `now` to skip ahead.
func advance(now: float) -> void:
	if not _is_host():
		return
	for target_id: int in _roster.get_peer_ids():
		if not _roster.revive_holds(target_id):
			_end_revive(target_id)
	for peer_id: int in _roster.get_peer_ids():
		var vitals: PlayerVitals = _roster.get_vitals(peer_id)
		var after: PlayerVitals = vitals.copy()
		if after.expire(now, settings) == PlayerVitals.NO_CHANGE:
			continue
		if vitals.condition == DEAD:
			_respawn.rpc(peer_id, _roster.respawn_point(peer_id), after.health, after.timer_ends_at)
		else:
			_end_revive(peer_id)
			_set_player_condition.rpc(peer_id, after.condition, after.health, after.timer_ends_at)


@rpc("authority", "call_local", "reliable")
func _apply_player_damage(
	peer_id: int, amount: float, health_after: float, condition: int, timer_ends_at: float,
	source_position: Vector3, kind: StringName,
) -> void:
	_deliver(_roster.take_hit.bind(
		peer_id, amount, health_after, condition, timer_ends_at, source_position, kind
	))


@rpc("authority", "call_local", "reliable")
func _set_player_condition(
	peer_id: int, condition: int, health: float, timer_ends_at: float
) -> void:
	_deliver(_roster.take_condition.bind(peer_id, condition, health, timer_ends_at, false))


## `reviver_peer_id` 0 ends the revive of `target_peer_id`.
@rpc("authority", "call_local", "reliable")
func _set_revive_progress(
	target_peer_id: int, reviver_peer_id: int, started_at: float, ends_at: float
) -> void:
	_deliver(_roster.take_revive_progress.bind(
		target_peer_id, reviver_peer_id, started_at, ends_at
	))


## `world_position` is canonical.
@rpc("authority", "call_local", "reliable")
func _respawn(peer_id: int, world_position: Vector3, health: float, protected_until: float) -> void:
	_deliver(_roster.take_respawn.bind(peer_id, world_position, health, protected_until))


## What player `peer_id`'s entry already was when this peer joined.
@rpc("authority", "call_remote", "reliable")
func _catch_up_player(
	peer_id: int, condition: int, health: float, timer_ends_at: float, reviver_peer_id: int,
	revive_started_at: float, revive_ends_at: float,
) -> void:
	_deliver(_roster.take_catch_up.bind(
		peer_id, condition, health, timer_ends_at,
		reviver_peer_id, revive_started_at, revive_ends_at,
	))


@rpc("any_peer", "call_remote", "reliable")
func _request_revive(target_peer_id: int, holding: bool) -> void:
	_deliver(_take_revive_request.bind(multiplayer.get_remote_sender_id(), target_peer_id, holding))


## Runs `change`, made by the RPC being received, as its sender's link
## (NetManager.links) delivers what that sender sends reliably.
func _deliver(change: Callable) -> void:
	NetManager.links.deliver(multiplayer.get_remote_sender_id(), change, true)


## A revive starts only as VitalsRoster.may_start_revive() allows. Only its
## reviver can stop it.
func _take_revive_request(sender: int, target_peer_id: int, holding: bool) -> void:
	var target: PlayerVitals = _roster.get_vitals(target_peer_id)
	if not _is_host() or target == null:
		return
	if holding and _roster.may_start_revive(sender, target_peer_id):
		var now: float = NetManager.session_time()
		_set_revive_progress.rpc(target_peer_id, sender, now, now + settings.revive_seconds)
	elif not holding and target.reviver_peer_id == sender:
		_end_revive(target_peer_id)


func _end_revive(target_peer_id: int) -> void:
	var target: PlayerVitals = _roster.get_vitals(target_peer_id)
	if target != null and target.is_being_revived():
		_set_revive_progress.rpc(target_peer_id, 0, 0.0, 0.0)


## Once nobody is up, no downed player waits long for a revive that cannot come.
func _apply_wipe_rule(now: float) -> void:
	if _roster.anyone_alive(0):
		return
	for peer_id: int in _roster.get_peer_ids():
		var after: PlayerVitals = _roster.get_vitals(peer_id).copy()
		if after.shorten_for_wipe(now, settings):
			_set_player_condition.rpc(peer_id, DOWNED, after.health, after.timer_ends_at)


## A newcomer starts ALIVE at full health on every peer, and learns every
## entry. The roster can name a peer just before or after its connection
## exists, and the host's own id joins when it starts hosting.
func _on_player_joined(peer_id: int) -> void:
	if not _is_host():
		return
	_roster.erase(peer_id)
	_set_player_condition.rpc(peer_id, ALIVE, settings.max_health, 0.0)
	if peer_id == multiplayer.get_unique_id() or not multiplayer.get_peers().has(peer_id):
		return
	for known_id: int in _roster.get_peer_ids():
		var known: PlayerVitals = _roster.get_vitals(known_id)
		_catch_up_player.rpc_id(
			peer_id, known_id, known.condition, known.health, known.timer_ends_at,
			known.reviver_peer_id, known.revive_started_at, known.revive_ends_at,
		)


func _on_player_left(peer_id: int) -> void:
	if _is_host():
		_end_revive(_roster.revive_target_of(peer_id))
		_end_revive(peer_id)
	_roster.erase(peer_id)
	if _is_host():
		_apply_wipe_rule(NetManager.session_time())


## A client copy in tests is not the host, nor is a peer whose link has gone.
func _is_host() -> bool:
	return NetRole.is_host(self)
