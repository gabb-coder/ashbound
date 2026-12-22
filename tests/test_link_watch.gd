extends GutTest
## Links that have closed are noticed before a physics step sends over them.

const PEER_ID: int = 4711


## Notes in its physics step, as whatever sends then would, who is linked up.
class Sender:
	extends Node
	var peers: Array[PackedInt32Array] = []

	func _init() -> void:
		process_physics_priority = -1000

	func _physics_process(_delta: float) -> void:
		peers.append(multiplayer.get_peers())


func test_a_link_closed_between_frames_is_gone_before_the_physics_step() -> void:
	# A session of its own, so that nothing of the game's is sent over it.
	var root: Node = add_child_autofree(Node.new())
	var session: MultiplayerAPI = MultiplayerAPI.create_default_interface()
	get_tree().set_multiplayer(session, root.get_path())
	var rtc: WebRTCMultiplayerPeer = WebRTCMultiplayerPeer.new()
	rtc.create_server()
	session.multiplayer_peer = rtc
	var connection: FakePeerConnection = FakePeerConnection.new()
	rtc.add_peer(connection, PEER_ID)
	connection.state = WebRTCPeerConnection.STATE_CONNECTED
	session.poll()
	assert_eq(session.get_peers(), PackedInt32Array([PEER_ID]))

	var sender: Sender = Sender.new()
	root.add_child(sender)
	var close: Callable = func() -> void:
		connection.close_channels()
		sender.peers.clear()
	# Closes ahead of the watch's look, with no look of the engine's between
	# that and the step.
	get_tree().physics_frame.connect(close, CONNECT_ONE_SHOT)
	root.add_child(LinkWatch.new())
	await wait_physics_frames(2)
	assert_eq(sender.peers[0], PackedInt32Array())
	get_tree().set_multiplayer(null, root.get_path())


func test_the_rooms_watch_their_links() -> void:
	assert_eq(NetManager.rooms.find_children("*", "LinkWatch", false, false).size(), 1)
