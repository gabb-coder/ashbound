extends Node
## Owns the ENet session: hosting, joining, leaving, and keeping the
## GameState roster in step with connected peers.
##
## The host is authoritative. It chooses the world seed and sends it to each
## peer that connects, which also covers late joiners. Its clock is the
## session's clock: clients keep asking it the time, so that a moment one
## peer names (when a round was fired) means the same on every other.

const HOST_PEER_ID: int = 1
const MAX_WORLD_SEED: int = 0x7FFFFFFF

const MILLISECONDS_PER_SECOND: float = 1000.0

const END_LEFT: StringName = &"left"
const END_CONNECTION_FAILED: StringName = &"connection_failed"
const END_HOST_DISCONNECTED: StringName = &"host_disconnected"

@export var default_port: int = 7777
@export var default_address: String = "127.0.0.1"
## How long a join attempt may stay unanswered before it counts as failed.
@export var connect_timeout_seconds: float = 8.0

## Seconds between a client's questions to the host about the time: while
## it has had fewer than `clock_settle_answers`, and after that.
@export var clock_settle_seconds: float = 0.1
@export var clock_settle_answers: int = 8
@export var clock_steady_seconds: float = 2.0
## How ENet measures each connection for its unreliable-packet back-off: the
## measuring interval in milliseconds, and how fast it recovers. See
## _keep_unreliable_flowing(); these are ENet's own defaults.
@export var throttle_interval_ms: int = 5000
@export var throttle_acceleration: int = 2

## This peer's estimate of the host's clock.
var clock: NetClock = NetClock.new()
## Every RPC handler hands its work to this, which runs it at once unless a
## check has made what this peer receives late, uneven or lossy (configure).
var links: NetLinks = NetLinks.new()

## Set while connecting or connected to someone else's session.
var _is_client: bool = false
var _clock_wait: float = 0.0
var _clock_answers: int = 0


func _ready() -> void:
	links.local_id_source = multiplayer.get_unique_id
	links.time_source = local_time
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	links.pump(local_time())
	if not is_connected_to_host():
		return
	_clock_wait -= delta
	if _clock_wait <= 0.0:
		var settled: bool = _clock_answers >= clock_settle_answers
		_clock_wait = clock_steady_seconds if settled else clock_settle_seconds
		_ask_time.rpc_id(HOST_PEER_ID, local_time())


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


## ENet throws away unreliable packets on purpose when a connection's round
## trip turns unsteady, to ease congestion. A stalled frame on either side
## looks the same to it, and then movement updates and shot reports go
## missing on a perfectly good link. This session sends far too little for
## congestion to be the cause, so the back-off is switched off for the
## connection to `peer_id`.
func _keep_unreliable_flowing(peer_id: int) -> void:
	var enet: ENetMultiplayerPeer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null:
		return
	var connection: ENetPacketPeer = enet.get_peer(peer_id)
	if connection != null:
		connection.throttle_configure(throttle_interval_ms, throttle_acceleration, 0)


func _connection_status() -> MultiplayerPeer.ConnectionStatus:
	return multiplayer.multiplayer_peer.get_connection_status()


## Clears the roster while this peer still has its session role, so that
## player_left listeners see the same is_host() they saw during the session.
func _end_session(reason: StringName) -> void:
	GameState.reset()
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_is_client = false
	clock.reset()
	links.clear()
	_clock_wait = 0.0
	_clock_answers = 0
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
	_clock_answers += 1
	clock.add_answer(asked_at, host_time, local_time())


func _take_world_seed(world_seed: int) -> void:
	GameState.world_seed = world_seed


func _on_peer_connected(peer_id: int) -> void:
	GameState.add_player(peer_id)
	if is_host():
		_keep_unreliable_flowing(peer_id)
		_receive_world_seed.rpc_id(peer_id, GameState.world_seed)


func _on_peer_disconnected(peer_id: int) -> void:
	GameState.remove_player(peer_id)


func _on_connected_to_server() -> void:
	_keep_unreliable_flowing(HOST_PEER_ID)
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
