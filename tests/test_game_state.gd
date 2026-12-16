extends GutTest


func before_each() -> void:
	GameState.reset()


func after_all() -> void:
	GameState.reset()


func test_add_player_lists_and_announces() -> void:
	watch_signals(EventBus)
	assert_true(GameState.add_player(7))
	assert_true(GameState.has_player(7))
	assert_eq(GameState.player_count(), 1)
	assert_signal_emitted_with_parameters(EventBus, "player_joined", [7])


func test_add_player_rejects_duplicate() -> void:
	GameState.add_player(7)
	watch_signals(EventBus)
	assert_false(GameState.add_player(7))
	assert_eq(GameState.player_count(), 1)
	assert_signal_not_emitted(EventBus, "player_joined")


func test_add_player_rejects_when_full() -> void:
	for peer_id: int in range(1, GameState.MAX_PLAYERS + 1):
		assert_true(GameState.add_player(peer_id))
	assert_true(GameState.is_full())
	assert_false(GameState.add_player(99))
	assert_false(GameState.has_player(99))


func test_remove_player_unlists_and_announces() -> void:
	GameState.add_player(7)
	watch_signals(EventBus)
	assert_true(GameState.remove_player(7))
	assert_false(GameState.has_player(7))
	assert_signal_emitted_with_parameters(EventBus, "player_left", [7])


func test_remove_unknown_player_does_nothing() -> void:
	watch_signals(EventBus)
	assert_false(GameState.remove_player(7))
	assert_signal_not_emitted(EventBus, "player_left")


func test_player_ids_are_sorted() -> void:
	GameState.add_player(30)
	GameState.add_player(1)
	GameState.add_player(20)
	assert_eq(GameState.get_player_ids(), [1, 20, 30])


func test_reset_announces_each_player_and_clears_seed() -> void:
	GameState.world_seed = 1234
	GameState.add_player(1)
	GameState.add_player(2)
	watch_signals(EventBus)
	GameState.reset()
	assert_eq(GameState.player_count(), 0)
	assert_eq(GameState.world_seed, 0)
	assert_signal_emit_count(EventBus, "player_left", 2)
