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


func test_player_positions_are_stored_per_peer() -> void:
	assert_false(GameState.has_player_position(7))
	GameState.set_player_position(7, Vector3(1.0, 2.0, 3.0))
	GameState.set_player_position(8, Vector3(4.0, 5.0, 6.0))
	assert_true(GameState.has_player_position(7))
	assert_eq(GameState.get_player_position(7), Vector3(1.0, 2.0, 3.0))
	GameState.clear_player_position(7)
	assert_false(GameState.has_player_position(7))
	assert_eq(GameState.get_player_position(8), Vector3(4.0, 5.0, 6.0))
	GameState.clear_player_position(8)


func test_reset_announces_each_player_and_clears_seed() -> void:
	GameState.world_seed = 1234
	GameState.add_player(1)
	GameState.add_player(2)
	watch_signals(EventBus)
	GameState.reset()
	assert_eq(GameState.player_count(), 0)
	assert_eq(GameState.world_seed, 0)
	assert_signal_emit_count(EventBus, "player_left", 2)


func test_arcade_feedback_is_off_by_default_and_announces_changes() -> void:
	assert_false(GameState.arcade_feedback)
	watch_signals(EventBus)
	GameState.arcade_feedback = true
	assert_signal_emitted_with_parameters(EventBus, "arcade_feedback_changed", [true])
	GameState.arcade_feedback = true
	assert_signal_emit_count(EventBus, "arcade_feedback_changed", 1, "no repeat for no change")
	GameState.reset()
	assert_true(GameState.arcade_feedback, "a player's own choice outlives the session")
	GameState.arcade_feedback = false


func test_what_is_played_outlives_the_session_and_announces_changes() -> void:
	assert_eq(GameState.world_kind, GameState.WorldKind.FREE)
	watch_signals(EventBus)
	GameState.world_kind = GameState.WorldKind.STORY
	GameState.world_kind = GameState.WorldKind.STORY
	assert_signal_emit_count(EventBus, "world_kind_changed", 1, "no repeat for no change")
	assert_signal_emitted_with_parameters(
		EventBus, "world_kind_changed", [GameState.WorldKind.STORY]
	)
	GameState.reset()
	assert_eq(GameState.world_kind, GameState.WorldKind.STORY)
	GameState.world_kind = GameState.WorldKind.FREE


func test_every_position_can_be_forgotten_at_once() -> void:
	GameState.set_player_position(7, Vector3.ONE)
	GameState.set_player_position(8, Vector3.UP)
	GameState.clear_player_positions()
	assert_false(GameState.has_player_position(7) or GameState.has_player_position(8))
