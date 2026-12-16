class_name PlayerSpawner
extends Node
## Keeps one Player node per peer in the session and carries movement and
## shots between them. Each peer simulates only its own player and sends its
## state here; every other peer's copy follows what it receives.
##
## Offline there is a single local player. The host hands every joining
## client a free spawn slot. Must sit at the same node path on every peer,
## since state is sent to this node.

const MILLISECONDS_PER_SECOND: float = 1000.0
const NO_SLOT: int = -1

@export var player_scene: PackedScene
## Metres between players' starting positions.
@export var spawn_spacing: float = 2.0
## How often this peer sends its own player's state.
@export var send_rate_hz: float = 20.0
## Slack on a weapon's range when judging whether a reported shot could have
## come from where its player is.
@export var shot_range_tolerance: float = 4.0

var _players: Dictionary[int, Player] = {}
var _send_wait: float = 0.0
var _refresh_queued: bool = false
## Where the local player stood when it was last replaced, so that leaving a
## session does not move you.
var _carried_transform: Variant = null
## Host only: the spawn slot each peer in the session was given.
var _slots: Dictionary[int, int] = {}
## Client only: the spawn point the host assigned, until the player for this
## session exists to be put there.
var _assigned_spawn_point: Variant = null
var _shot_limiter: ClaimRateLimiter = ClaimRateLimiter.new()


func _ready() -> void:
	EventBus.player_joined.connect(_on_player_joined)
	EventBus.player_left.connect(_on_player_left)
	EventBus.session_started.connect(_queue_refresh)
	EventBus.session_ended.connect(_queue_refresh.unbind(1))
	EventBus.local_shot_fired.connect(_on_local_shot_fired)
	sync_players(_desired_players())


func _physics_process(delta: float) -> void:
	var local_player: Player = get_local_player()
	if local_player == null or not _session_is_live():
		return
	_send_wait -= delta
	if _send_wait > 0.0:
		return
	_send_wait = 1.0 / send_rate_hz
	_receive_player_state.rpc(
		local_player.get_world_position(), local_player.get_yaw(), local_player.get_pitch()
	)


func get_player(peer_id: int) -> Player:
	return _players.get(peer_id)


func get_local_player() -> Player:
	for player: Player in _players.values():
		if player.is_local():
			return player
	return null


func player_count() -> int:
	return _players.size()


## The spawn slot the host gave `peer_id`, or NO_SLOT. Only the host knows.
func get_spawn_slot(peer_id: int) -> int:
	return _slots.get(peer_id, NO_SLOT)


## Makes the spawned players match `desired`, a map of peer id to whether that
## player is this peer's own. Players already correct are left untouched.
func sync_players(desired: Dictionary[int, bool]) -> void:
	for peer_id: int in _players.keys():
		if desired.get(peer_id) != _players[peer_id].is_local():
			_despawn(peer_id)
	var peer_ids: Array[int] = desired.keys()
	peer_ids.sort()
	for index: int in peer_ids.size():
		if not _players.has(peer_ids[index]):
			_spawn(peer_ids[index], desired[peer_ids[index]], index)
	_place_on_assigned_spawn_point()


## Applies movement reported by `peer_id` for its own player. Reports for
## players this peer does not know, or for its own player, are ignored.
func apply_player_state(peer_id: int, world_position: Vector3, yaw: float, pitch: float) -> void:
	var player: Player = _players.get(peer_id)
	if player == null or player.is_local():
		return
	if not world_position.is_finite() or not is_finite(yaw) or not is_finite(pitch):
		return
	player.push_remote_state(_now(), world_position, yaw, pitch)


## Draws a shot `peer_id` reported for its own player. Shots shown this way
## are cosmetic, so a report that is implausible, or that comes faster than
## the weapon fires, is simply dropped.
func apply_remote_shot(peer_id: int, end_world_position: Vector3, did_hit: bool) -> void:
	var player: Player = _players.get(peer_id)
	if player == null or player.is_local() or not end_world_position.is_finite():
		return
	var weapon: WeaponData = player.get_weapon_data()
	var reach: float = weapon.max_range + shot_range_tolerance
	if player.get_world_position().distance_to(end_world_position) > reach:
		return
	if _shot_limiter.allow(peer_id, weapon.seconds_per_shot(), _now()):
		player.show_remote_shot(end_world_position, did_hit)


## `world_position` is canonical. The sender can only ever move its own player.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _receive_player_state(world_position: Vector3, yaw: float, pitch: float) -> void:
	apply_player_state(multiplayer.get_remote_sender_id(), world_position, yaw, pitch)


## `end_world_position` is canonical. The sender can only ever show shots
## from its own player.
@rpc("any_peer", "call_remote", "unreliable")
func _receive_shot(end_world_position: Vector3, did_hit: bool) -> void:
	apply_remote_shot(multiplayer.get_remote_sender_id(), end_world_position, did_hit)


func _on_local_shot_fired(end_world_position: Vector3, did_hit: bool) -> void:
	if _session_is_live():
		_receive_shot.rpc(end_world_position, did_hit)


func _now() -> float:
	return Time.get_ticks_msec() / MILLISECONDS_PER_SECOND


## The host decides where a joining client starts. `world_position` is
## canonical.
@rpc("authority", "call_remote", "reliable")
func _receive_spawn_point(world_position: Vector3) -> void:
	if not world_position.is_finite():
		return
	_assigned_spawn_point = world_position
	_place_on_assigned_spawn_point()


func _on_player_joined(peer_id: int) -> void:
	if NetManager.is_online() and NetManager.is_host():
		_slots[peer_id] = _lowest_free_slot()
		# The roster can name a peer just before or after its connection exists.
		if multiplayer.get_peers().has(peer_id):
			_receive_spawn_point.rpc_id(peer_id, _slot_position(_slots[peer_id]))
	_queue_refresh()


func _on_player_left(peer_id: int) -> void:
	_slots.erase(peer_id)
	_shot_limiter.forget(peer_id)
	_queue_refresh()


func _lowest_free_slot() -> int:
	var slot: int = 0
	while _slots.values().has(slot):
		slot += 1
	return slot


func _slot_position(slot: int) -> Vector3:
	return Vector3(slot * spawn_spacing, 0.0, 0.0)


## Waits until this peer's player for the session exists; the host's message
## can arrive while the solo player is still standing in.
func _place_on_assigned_spawn_point() -> void:
	var local_player: Player = _players.get(NetManager.local_peer_id())
	if _assigned_spawn_point == null or local_player == null or NetManager.is_host():
		return
	local_player.global_position = WorldOrigin.to_local(_assigned_spawn_point)
	local_player.velocity = Vector3.ZERO
	_assigned_spawn_point = null


## Roster and session changes arrive in bursts while a session starts or
## ends; one refresh after the burst avoids replacing players needlessly.
func _queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	if not _session_is_live():
		_slots.clear()
		_assigned_spawn_point = null
	sync_players(_desired_players())


func _desired_players() -> Dictionary[int, bool]:
	var desired: Dictionary[int, bool] = {}
	if _session_is_live():
		for peer_id: int in GameState.get_player_ids():
			desired[peer_id] = peer_id == NetManager.local_peer_id()
	else:
		desired[NetManager.HOST_PEER_ID] = true
	return desired


## False offline and while a client is still connecting.
func _session_is_live() -> bool:
	return NetManager.is_online() and (NetManager.is_host() or NetManager.is_connected_to_host())


func _spawn(peer_id: int, is_local: bool, slot: int) -> void:
	var player: Player = player_scene.instantiate()
	player.name = str(peer_id)
	player.set_multiplayer_authority(peer_id)
	add_child(player)
	# A client entering a session starts in the host's world, where the host
	# says. Anyone else replacing their own player (leaving a session) stays
	# put. Other spawns stand on a slot until their real position is known.
	var joining_as_client: bool = peer_id != NetManager.HOST_PEER_ID
	if is_local and _carried_transform != null and not joining_as_client:
		player.global_transform = _carried_transform
	else:
		player.global_position = WorldOrigin.to_local(_slot_position(slot))
	if is_local:
		_carried_transform = null
	_players[peer_id] = player


func _despawn(peer_id: int) -> void:
	var player: Player = _players[peer_id]
	if player.is_local():
		_carried_transform = player.global_transform
	_players.erase(peer_id)
	remove_child(player)
	player.queue_free()
