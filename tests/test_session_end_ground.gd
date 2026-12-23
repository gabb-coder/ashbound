extends StreamingCase
## When a session ends, a former client stays where it stood, on the ground it
## had: nothing is built or dropped for where the host was.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const MY_ID: int = 4711
const LINK_SECONDS: float = 5.0
const HOST_AT: Vector2i = -FAR
## Slow enough that every frame holds a physics step.
const SLOW_FPS: int = 30
const WATCHED_TICKS: int = 60

var _spawner: PlayerSpawner
var _connection: FakePeerConnection


func after_each() -> void:
	Engine.max_fps = 0
	if is_instance_valid(_spawner):
		_spawner.free()
	super()


func test_leaving_keeps_the_ground() -> void:
	await _join()
	NetManager.leave_game()
	await _assert_nothing_moved()


func test_a_host_that_leaves_keeps_the_ground_too() -> void:
	await _join()
	Engine.max_fps = SLOW_FPS
	await wait_process_frames(3)
	await get_tree().process_frame
	# After this frame's own look at the links, so a physics step finds it first.
	_connection.close_channels()
	await _assert_nothing_moved()


func _join() -> void:
	stream()
	_spawner = PlayerSpawner.new()
	_spawner.player_scene = PLAYER_SCENE
	add_child(_spawner)
	await wait_physics_frames(3)
	var peer: WebRTCMultiplayerPeer = WebRTCMultiplayerPeer.new()
	peer.create_client(MY_ID)
	_connection = FakePeerConnection.new()
	peer.add_peer(_connection, NetManager.HOST_PEER_ID)
	NetManager.start_joining(peer, LINK_SECONDS)
	_connection.state = WebRTCPeerConnection.STATE_CONNECTED
	await wait_physics_frames(5)
	assert_true(NetManager.is_connected_to_host())
	_spawner._take_spawn_point(on_ground(FAR))
	await wait_physics_frames(5)
	_spawner.get_state_sync().apply_player_state(
		NetManager.HOST_PEER_ID, 1.0, on_ground(HOST_AT), 0.0, 0.0, 0
	)
	await wait_physics_frames(WATCHED_TICKS)
	assert_eq(manager.late_builds, 0, "before the end")
	loaded.clear()
	unloaded.clear()


func _assert_nothing_moved() -> void:
	await wait_physics_frames(WATCHED_TICKS)
	assert_false(NetManager.is_online())
	assert_eq(manager.late_builds, 0)
	assert_eq(unloaded, [] as Array[Vector2i])
	assert_false(manager.has_chunk(HOST_AT))
	assert_true(manager.has_chunk(FAR))
