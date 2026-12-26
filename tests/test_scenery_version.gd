extends GutTest
## Two builds that fill the land differently do not play together: each would
## walk through the other's walls. Here this process joins a host that is a
## node with a MultiplayerAPI of its own, over a real ENet connection.

const PORT: int = 47931
const ENOUGH_FRAMES: int = 240
const SEED: int = 77

var _host: Node
var _said: StubNetManager
var _seed_before: int


func before_each() -> void:
	_seed_before = GameState.ground_seed
	GameState.ground_seed = SEED + 1
	_host = Node.new()
	_host.name = "HostPeer"
	add_child_autofree(_host)
	_said = StubNetManager.new()
	_said.name = "NetManager"
	_host.add_child(_said)
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	assert_eq(peer.create_server(PORT), OK)
	var api: SceneMultiplayer = SceneMultiplayer.new()
	get_tree().set_multiplayer(api, _host.get_path())
	api.multiplayer_peer = peer
	watch_signals(EventBus)


func after_each() -> void:
	NetManager.leave_game()
	_host.multiplayer.multiplayer_peer.close()
	get_tree().set_multiplayer(null, _host.get_path())
	GameState.world_kind = GameState.WorldKind.FREE
	GameState.ground_seed = _seed_before


func _join() -> int:
	assert_eq(NetManager.join_game("127.0.0.1", PORT), OK)
	for frame: int in ENOUGH_FRAMES:
		if _host.multiplayer.get_peers().size() > 0 and NetManager.is_online():
			break
		await wait_process_frames(1)
	return _host.multiplayer.get_peers()[0]


func _wait_until(done: Callable) -> void:
	for frame: int in ENOUGH_FRAMES:
		if done.call():
			return
		await wait_process_frames(1)


func test_a_host_of_the_same_version_is_joined() -> void:
	var guest: int = await _join()
	_said._receive_world_seed.rpc_id(guest, SEED, GameState.WorldKind.FREE, SceneryPlan.VERSION)
	await _wait_until(func() -> bool: return GameState.ground_seed == SEED)
	assert_eq(GameState.ground_seed, SEED)
	assert_signal_not_emitted(EventBus, "session_ended")


func test_a_host_that_says_no_version_is_left() -> void:
	# As every build before this one speaks: two arguments.
	var guest: int = await _join()
	_said._receive_world_seed.rpc_id(guest, SEED, GameState.WorldKind.FREE)
	await _assert_left()


func test_a_host_of_another_version_is_left() -> void:
	var guest: int = await _join()
	_said._receive_world_seed.rpc_id(guest, SEED, GameState.WorldKind.STORY, SceneryPlan.VERSION + 1)
	await _assert_left()


func _assert_left() -> void:
	await _wait_until(func() -> bool: return not NetManager.is_online())
	assert_false(NetManager.is_online())
	assert_signal_emitted_with_parameters(
		EventBus, "session_ended", [NetManager.END_OTHER_VERSION]
	)
	assert_eq(GameState.ground_seed, SEED + 1, "and its ground is not taken")
	assert_eq(GameState.world_kind, GameState.WorldKind.FREE)
