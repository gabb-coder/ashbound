extends GutTest
## Single-process checks. Host/client/late-join behaviour across processes is
## covered by tests/manual/net_smoke.sh.

const TEST_PORT: int = 47777


func after_each() -> void:
	NetManager.leave_game()


func test_starts_offline_with_host_authority() -> void:
	assert_false(NetManager.is_online())
	assert_true(NetManager.is_host())


func test_host_game_starts_session() -> void:
	watch_signals(EventBus)
	assert_eq(NetManager.host_game(TEST_PORT), OK)
	assert_true(NetManager.is_online())
	assert_true(NetManager.is_host())
	assert_eq(GameState.get_player_ids(), [NetManager.HOST_PEER_ID])
	assert_ne(GameState.world_seed, 0)
	assert_signal_emitted(EventBus, "session_started")


func test_host_game_twice_is_rejected() -> void:
	NetManager.host_game(TEST_PORT)
	var world_seed: int = GameState.world_seed
	assert_eq(NetManager.host_game(TEST_PORT), ERR_ALREADY_IN_USE)
	assert_eq(NetManager.join_game("127.0.0.1", TEST_PORT), ERR_ALREADY_IN_USE)
	assert_eq(GameState.world_seed, world_seed)


func test_leave_game_clears_session() -> void:
	NetManager.host_game(TEST_PORT)
	watch_signals(EventBus)
	NetManager.leave_game()
	assert_false(NetManager.is_online())
	assert_eq(GameState.player_count(), 0)
	assert_eq(GameState.world_seed, 0)
	assert_signal_emitted_with_parameters(EventBus, "session_ended", [NetManager.END_LEFT])


func test_leave_game_when_offline_does_nothing() -> void:
	watch_signals(EventBus)
	NetManager.leave_game()
	assert_signal_not_emitted(EventBus, "session_ended")


func test_port_is_free_again_after_leaving() -> void:
	NetManager.host_game(TEST_PORT)
	NetManager.leave_game()
	assert_eq(NetManager.host_game(TEST_PORT), OK)
