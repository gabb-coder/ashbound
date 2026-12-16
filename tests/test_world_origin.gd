extends GutTest

const TOLERANCE: float = 0.001


func before_each() -> void:
	WorldOrigin.reset()


func after_all() -> void:
	WorldOrigin.reset()


func test_local_and_world_match_before_any_shift() -> void:
	var position: Vector3 = Vector3(12.5, -3.0, 40.25)
	assert_eq(WorldOrigin.to_world(position), position)
	assert_eq(WorldOrigin.to_local(position), position)


func test_round_trip_with_offset() -> void:
	WorldOrigin.offset = Vector3i(2048, 16, -1024)
	var local: Vector3 = Vector3(7.5, 1.25, -30.0)
	var world: Vector3 = WorldOrigin.to_world(local)
	assert_eq(world, Vector3(2055.5, 17.25, -1054.0))
	assert_almost_eq(WorldOrigin.to_local(world), local, Vector3.ONE * TOLERANCE)


func test_no_shift_at_or_inside_threshold() -> void:
	watch_signals(EventBus)
	var at_threshold: Vector3 = Vector3(WorldOrigin.shift_threshold, 0.0, 0.0)
	assert_false(WorldOrigin.update_origin(at_threshold))
	assert_eq(WorldOrigin.offset, Vector3i.ZERO)
	assert_signal_not_emitted(EventBus, "world_origin_shifted")


func test_shift_past_threshold_moves_origin_to_player() -> void:
	watch_signals(EventBus)
	var player: Vector3 = Vector3(WorldOrigin.shift_threshold + 88.4, 10.6, -3.2)
	assert_true(WorldOrigin.update_origin(player))
	assert_eq(WorldOrigin.offset, Vector3i(600, 11, -3))
	assert_signal_emitted_with_parameters(
		EventBus, "world_origin_shifted", [Vector3(600.0, 11.0, -3.0)]
	)


func test_shift_preserves_world_position() -> void:
	var player: Vector3 = Vector3(700.4, 0.0, 300.7)
	var world_before: Vector3 = WorldOrigin.to_world(player)
	WorldOrigin.update_origin(player)
	var player_after: Vector3 = player - Vector3(WorldOrigin.offset)
	assert_lt(player_after.length(), 1.0, "player ends up next to the new origin")
	assert_almost_eq(
		WorldOrigin.to_world(player_after), world_before, Vector3.ONE * TOLERANCE
	)


func test_shifts_accumulate() -> void:
	var step: Vector3 = Vector3(0.0, 0.0, WorldOrigin.shift_threshold + 1.0)
	WorldOrigin.update_origin(step)
	WorldOrigin.update_origin(step)
	assert_eq(WorldOrigin.offset, Vector3i(0, 0, 1026))


func test_reset_clears_offset() -> void:
	WorldOrigin.offset = Vector3i(5, 6, 7)
	WorldOrigin.reset()
	assert_eq(WorldOrigin.offset, Vector3i.ZERO)
