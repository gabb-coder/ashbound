extends Node
## Owns the session: hosting, joining, leaving, and keeping the GameState
## roster in step with connected peers. It runs over any MultiplayerPeer with
## a host at its centre: start_hosting() and start_joining() take one ready
## made, host_game() and join_game() make an ENet one.
##
## The host is authoritative. It chooses the world seed and sends it to each
## peer that connects, which also covers late joiners. Its clock is the
## session's clock: clients keep asking it the time, so that a moment one
## peer names (when a round was fired) means the same on every other.

const HOST_PEER_ID: int = 1

const MILLISECONDS_PER_SECOND: float = 1000.0

const END_LEFT: StringName = &"left"
const END_CONNECTION_FAILED: StringName = &"connection_failed"
const END_HOST_DISCONNECTED: StringName = &"host_disconnected"

@export var default_port: int = 7777
@export var default_address: String = "127.0.0.1"
## How long a join attempt may stay unanswered before it counts as failed.
@export var connect_timeout_seconds: float = 8.0

## This peer's estimate of the host's clock.
var clock: NetClock = NetClock.new()
## Every RPC handler hands its work to this, which runs it at once unless a
## check has made what this peer receives late, uneven or lossy (configure).
var links: NetLinks = NetLinks.new()
## Starts sessions between browser pages, by room code. It has no RPCs.
var rooms: RoomService = RoomService.new()

## Set while connecting or connected to someone else's session.
var _is_client: bool = false
var _session_clock: SessionClock = SessionClock.new()
var _host_pulse: HostPulse = HostPulse.new()


func _ready() -> void:
	links.local_id_source = multiplayer.get_unique_id
	links.time_source = local_time
	links.arrived.connect(_host_pulse.heard)
	rooms.name = "Rooms"
	add_child(rooms)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	links.pump(local_time())
	if not is_connected_to_host():
		return
	if _session_clock.tick(delta):
		_ask_time.rpc_id(HOST_PEER_ID, local_time())
	if _host_pulse.tick(delta):
		EventBus.host_silent_changed.emit(is_host_silent())


func host_game(port: int = default_port) -> Error:
	if is_online():
		return ERR_ALREADY_IN_USE
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var error: Error = peer.create_server(port, GameState.MAX_PLAYERS - 1)
	if error == OK:
		start_hosting(peer)
	return error


## Hosts on `peer`, a server peer that is already open to others.
func start_hosting(peer: MultiplayerPeer) -> void:
	multiplayer.multiplayer_peer = peer
	GameState.reset()
	GameState.world_seed = GameState.ground_seed
	GameState.add_player(HOST_PEER_ID)
	EventBus.session_started.emit()


## Starts connecting; see start_joining().
func join_game(address: String = default_address, port: int = default_port) -> Error:
	if is_online():
		return ERR_ALREADY_IN_USE
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var error: Error = peer.create_client(address, port)
	if error == OK:
		start_joining(peer, connect_timeout_seconds)
	return error


## Joins through `peer`, a client peer on its way to a host. The session has
## started once EventBus.session_started fires; EventBus.session_ended fires
## instead if that has not happened within `timeout_seconds`.
func start_joining(peer: MultiplayerPeer, timeout_seconds: float) -> void:
	GameState.reset()
	multiplayer.multiplayer_peer = peer
	_is_client = true
	get_tree().create_timer(timeout_seconds).timeout.connect(_on_connect_timeout.bind(peer))


func leave_game() -> void:
	if is_online():
		_end_session(END_LEFT)


## True while hosting, connecting, or connected.
func is_online() -> bool:
	return not multiplayer.multiplayer_peer is OfflineMultiplayerPeer


## True for the host, and also offline, where this peer simulates everything.
func is_host() -> bool:
	return not _is_client


## True on a client once its connection to the host is established.
func is_connected_to_host() -> bool:
	return _is_client and _connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## True on a client that has heard nothing from its host for a while.
func is_host_silent() -> bool:
	return _host_pulse.is_silent


## This peer's id. Offline it is the host id, since this peer acts as host.
func local_peer_id() -> int:
	if _is_client and _connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
		return multiplayer.get_unique_id()
	return HOST_PEER_ID


## The id this peer's own player carries. A client that is still connecting
## goes on playing as its solo player, which carries the host id until the
## session starts.
func local_player_id() -> int:
	return multiplayer.get_unique_id() if is_connected_to_host() else HOST_PEER_ID


## Seconds on this peer's own clock.
func local_time() -> float:
	return Time.get_ticks_msec() / MILLISECONDS_PER_SECOND


## Seconds on the session's clock: the host's own time, and on a client its
## best estimate of it. Stamp anything another peer has to place in time
## with this.
func session_time() -> float:
	return clock.to_session(local_time())


func _connection_status() -> MultiplayerPeer.ConnectionStatus:
	return multiplayer.multiplayer_peer.get_connection_status()


## Clears the roster while this peer still has its session role, so that
## player_left listeners see the same is_host() they saw during the session.
func _end_session(reason: StringName) -> void:
	GameState.reset()
	if _is_client:
		# From here on that id is this peer's own, and the host's place is not.
		GameState.clear_player_position(HOST_PEER_ID)
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_is_client = false
	clock.reset()
	links.clear()
	_session_clock.reset()
	_host_pulse.reset()
	EventBus.session_ended.emit(reason)


## A client asks the host what time it is. `asked_at` is the client's clock
## and comes straight back with the answer.
@rpc("any_peer", "call_remote", "unreliable")
func _ask_time(asked_at: float) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	links.deliver(sender, _answer_time.bind(sender, asked_at), false)


@rpc("authority", "call_remote", "unreliable")
func _tell_time(asked_at: float, host_time: float) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	links.deliver(sender, _take_time.bind(asked_at, host_time), false)


@rpc("authority", "call_remote", "reliable")
func _receive_world_seed(world_seed: int) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	links.deliver(sender, _take_world_seed.bind(world_seed), true)


## Held back by link conditioning, the asker may have left in the meantime.
func _answer_time(sender: int, asked_at: float) -> void:
	if is_host() and is_finite(asked_at) and multiplayer.get_peers().has(sender):
		_tell_time.rpc_id(sender, asked_at, local_time())


## The answer is timed when it is taken in, after any conditioning delay.
func _take_time(asked_at: float, host_time: float) -> void:
	_session_clock.answered()
	clock.add_answer(asked_at, host_time, local_time())


func _take_world_seed(world_seed: int) -> void:
	if world_seed < 1 or world_seed > GameState.MAX_WORLD_SEED:
		push_warning("The host sent an impossible world seed: %d" % world_seed)
		return
	GameState.world_seed = world_seed
	GameState.ground_seed = world_seed


func _on_peer_connected(peer_id: int) -> void:
	if is_host():
		# ENet turns a fifth player away itself; not every kind of peer does.
		if GameState.is_full():
			(multiplayer as SceneMultiplayer).disconnect_peer(peer_id)
			return
		EnetLink.keep_unreliable_flowing(multiplayer.multiplayer_peer, peer_id)
		# Before the roster: its listeners send this peer places in that world.
		_receive_world_seed.rpc_id(peer_id, GameState.world_seed)
	GameState.add_player(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	GameState.remove_player(peer_id)


func _on_connected_to_server() -> void:
	EnetLink.keep_unreliable_flowing(multiplayer.multiplayer_peer, HOST_PEER_ID)
	GameState.add_player(multiplayer.get_unique_id())
	EventBus.session_started.emit()


func _on_connection_failed() -> void:
	_end_session(END_CONNECTION_FAILED)


## `attempt` is the peer the timer was started for, so a timer left over from
## an earlier attempt cannot end a later one.
func _on_connect_timeout(attempt: MultiplayerPeer) -> void:
	var still_trying: bool = (
		multiplayer.multiplayer_peer == attempt
		and _connection_status() == MultiplayerPeer.CONNECTION_CONNECTING
	)
	if still_trying:
		_end_session(END_CONNECTION_FAILED)


func _on_server_disconnected() -> void:
	_end_session(END_HOST_DISCONNECTED)
