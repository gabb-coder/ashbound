extends Node
## Owns the ENet session: hosting, joining, leaving, and keeping the
## GameState roster in step with connected peers.
##
## The host is authoritative. It chooses the world seed and sends it to each
## peer that connects, which also covers late joiners.

const HOST_PEER_ID: int = 1
const MAX_WORLD_SEED: int = 0x7FFFFFFF

const END_LEFT: StringName = &"left"
const END_CONNECTION_FAILED: StringName = &"connection_failed"
const END_HOST_DISCONNECTED: StringName = &"host_disconnected"

@export var default_port: int = 7777
@export var default_address: String = "127.0.0.1"
## How long a join attempt may stay unanswered before it counts as failed.
@export var connect_timeout_seconds: float = 8.0

## Set while connecting or connected to someone else's session.
var _is_client: bool = false


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host_game(port: int = default_port) -> Error:
	if is_online():
		return ERR_ALREADY_IN_USE
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var error: Error = peer.create_server(port, GameState.MAX_PLAYERS - 1)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	GameState.reset()
	GameState.world_seed = randi_range(1, MAX_WORLD_SEED)
	GameState.add_player(HOST_PEER_ID)
	EventBus.session_started.emit()
	return OK


## Starts connecting. The session has started once EventBus.session_started
## fires; EventBus.session_ended fires instead if the attempt fails.
func join_game(address: String = default_address, port: int = default_port) -> Error:
	if is_online():
		return ERR_ALREADY_IN_USE
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var error: Error = peer.create_client(address, port)
	if error != OK:
		return error
	GameState.reset()
	multiplayer.multiplayer_peer = peer
	_is_client = true
	get_tree().create_timer(connect_timeout_seconds).timeout.connect(
		_on_connect_timeout.bind(peer)
	)
	return OK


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


## This peer's id. Offline it is the host id, since this peer acts as host.
func local_peer_id() -> int:
	if _is_client and _connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
		return multiplayer.get_unique_id()
	return HOST_PEER_ID


func _connection_status() -> MultiplayerPeer.ConnectionStatus:
	return multiplayer.multiplayer_peer.get_connection_status()


## Clears the roster while this peer still has its session role, so that
## player_left listeners see the same is_host() they saw during the session.
func _end_session(reason: StringName) -> void:
	GameState.reset()
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_is_client = false
	EventBus.session_ended.emit(reason)


@rpc("authority", "call_remote", "reliable")
func _receive_world_seed(world_seed: int) -> void:
	GameState.world_seed = world_seed


func _on_peer_connected(peer_id: int) -> void:
	GameState.add_player(peer_id)
	if is_host():
		_receive_world_seed.rpc_id(peer_id, GameState.world_seed)


func _on_peer_disconnected(peer_id: int) -> void:
	GameState.remove_player(peer_id)


func _on_connected_to_server() -> void:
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
