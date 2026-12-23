class_name PlayerSpawner
extends Node
## Keeps one Player node per peer in the session. Each peer simulates only
## its own player; every other peer's copy follows what that peer sends
## through the PlayerStateSync below this node.
##
## Offline there is a single local player. The host hands every joining
## client a free spawn slot. Must sit at the same node path on every peer,
## since spawn points and player state are sent to it and its child.

const NO_SLOT: int = -1
## The step of a story at which players start at story_start.
const WALK_IN_STEP: StringName = &"walk_in"
## The child that carries movement and shots. The same name on every peer.
const STATE_SYNC_NAME: StringName = &"StateSync"

@export var player_scene: PackedScene
## Metres between players' starting positions.
@export var spawn_spacing: float = 2.0
## Where the first slot is while a story is at its walk in, canonical: south
## of the arch, which players face as they are made.
@export var story_start: Vector3 = Vector3(-10.0, 0.0, 100.0)
## How often this peer sends its own player's state.
@export var send_rate_hz: float = 20.0
## How far a reported shot may start from where its player was last heard to
## be, in metres.
@export var shot_origin_tolerance: float = 4.0

var _players: Dictionary[int, Player] = {}
var _state_sync: PlayerStateSync
var _refresh_queued: bool = false
## Where the local player stood when it was last replaced, so that leaving a
## session does not move you.
var _carried_transform: Variant = null
## Host only: the spawn slot each peer in the session was given.
var _slots: Dictionary[int, int] = {}
## Client only: the spawn point the host assigned, until the player for this
## session exists to be put there.
var _assigned_spawn_point: Variant = null
## Client only: whether the player for this session has been put where the
## host said it starts.
var _is_placed: bool = false


func _ready() -> void:
	_state_sync = PlayerStateSync.new()
	_state_sync.name = STATE_SYNC_NAME
	_state_sync.players = self
	_state_sync.send_rate_hz = send_rate_hz
	_state_sync.shot_origin_tolerance = shot_origin_tolerance
	add_child(_state_sync)
	EventBus.player_joined.connect(_on_player_joined)
	EventBus.player_left.connect(_on_player_left)
	EventBus.session_started.connect(_queue_refresh)
	EventBus.session_ended.connect(_queue_refresh.unbind(1))
	sync_players(_desired_players())


func get_player(peer_id: int) -> Player:
	return _players.get(peer_id)


func get_local_player() -> Player:
	for player: Player in _players.values():
		if player.is_local():
			return player
	return null


func player_count() -> int:
	return _players.size()


## The node that carries players' movement and shots between peers.
func get_state_sync() -> PlayerStateSync:
	return _state_sync


## False offline and while a client is still connecting.
func session_is_live() -> bool:
	return NetManager.is_online() and (NetManager.is_host() or NetManager.is_connected_to_host())


## Whether this peer's own player is where the host wants it, so that the
## others can be told where it goes. A client's is not until the host's word
## of its spawn point has come: until then it stands in some other place.
func is_placed() -> bool:
	return NetManager.is_host() or _is_placed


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


## The host decides where a joining client starts. `world_position` is
## canonical.
@rpc("authority", "call_remote", "reliable")
func _receive_spawn_point(world_position: Vector3) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	NetManager.links.deliver(sender, _take_spawn_point.bind(world_position), true)


func _take_spawn_point(world_position: Vector3) -> void:
	if not world_position.is_finite():
		return
	_assigned_spawn_point = world_position
	_place_on_assigned_spawn_point()


func _on_player_joined(peer_id: int) -> void:
	if NetManager.is_online() and NetManager.is_host():
		_slots[peer_id] = _lowest_free_slot()
		# The roster can name a peer just before or after its connection exists.
		if multiplayer.get_peers().has(peer_id):
			var spawn_point: Vector3 = _slot_position(_slots[peer_id])
			_receive_spawn_point.rpc_id(peer_id, spawn_point)
			_state_sync.expect(peer_id, spawn_point)
	_queue_refresh()


func _on_player_left(peer_id: int) -> void:
	_slots.erase(peer_id)
	_queue_refresh()


func _lowest_free_slot() -> int:
	var slot: int = 0
	while _slots.values().has(slot):
		slot += 1
	return slot


func _slot_position(slot: int) -> Vector3:
	var walking_in: bool = Story.is_active() and Story.state.flag(StoryState.STEP) == WALK_IN_STEP
	var first: Vector3 = story_start if walking_in else Vector3.ZERO
	return first + Vector3(slot * spawn_spacing, 0.0, 0.0)


## Waits until this peer's player for the session exists; the host's message
## can arrive while the solo player is still standing in.
func _place_on_assigned_spawn_point() -> void:
	var local_player: Player = _players.get(NetManager.local_peer_id())
	if _assigned_spawn_point == null or local_player == null or NetManager.is_host():
		return
	local_player.place(_assigned_spawn_point)
	_assigned_spawn_point = null
	_is_placed = true


## Roster and session changes arrive in bursts while a session starts or
## ends; one refresh after the burst avoids replacing players needlessly.
func _queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	if not session_is_live():
		_slots.clear()
		_assigned_spawn_point = null
		_is_placed = false
	sync_players(_desired_players())


func _desired_players() -> Dictionary[int, bool]:
	var desired: Dictionary[int, bool] = {}
	if session_is_live():
		for peer_id: int in GameState.get_player_ids():
			desired[peer_id] = peer_id == NetManager.local_peer_id()
	else:
		desired[NetManager.HOST_PEER_ID] = true
	return desired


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
