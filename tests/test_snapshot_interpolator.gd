extends GutTest

const TOLERANCE: float = 0.0001

var _buffer: SnapshotInterpolator


func before_each() -> void:
	_buffer = SnapshotInterpolator.new()


func test_empty_buffer_has_nothing_to_sample() -> void:
	assert_true(_buffer.is_empty())
	assert_false(_buffer.sample(1.0))


func test_single_update_is_held_at_any_time() -> void:
	_buffer.push(1.0, Vector3(5.0, 0.0, 0.0), 0.3, -0.2)
	for time: float in [0.0, 1.0, 9.0]:
		assert_true(_buffer.sample(time))
		assert_eq(_buffer.position, Vector3(5.0, 0.0, 0.0))
		assert_almost_eq(_buffer.yaw, 0.3, TOLERANCE)
		assert_almost_eq(_buffer.pitch, -0.2, TOLERANCE)


func test_blends_between_the_two_surrounding_updates() -> void:
	_buffer.push(1.0, Vector3.ZERO, 0.0, 0.0)
	_buffer.push(2.0, Vector3(10.0, 0.0, -4.0), 1.0, 0.5)
	_buffer.push(3.0, Vector3(20.0, 0.0, -4.0), 1.0, 0.5)
	_buffer.sample(1.25)
	assert_almost_eq(_buffer.position, Vector3(2.5, 0.0, -1.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(_buffer.yaw, 0.25, TOLERANCE)
	assert_almost_eq(_buffer.pitch, 0.125, TOLERANCE)
	_buffer.sample(2.5)
	assert_almost_eq(_buffer.position, Vector3(15.0, 0.0, -4.0), Vector3.ONE * TOLERANCE)


func test_carries_on_briefly_past_the_newest_update() -> void:
	_buffer.push(1.0, Vector3.ZERO, 0.0, 0.0)
	_buffer.push(2.0, Vector3(10.0, 0.0, 0.0), 0.0, 0.0)
	_buffer.sample(2.05)
	assert_almost_eq(_buffer.position, Vector3(10.5, 0.0, 0.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(_buffer.velocity, Vector3(10.0, 0.0, 0.0), Vector3.ONE * TOLERANCE)


func test_stops_once_updates_have_been_missing_too_long() -> void:
	_buffer.push(1.0, Vector3.ZERO, 0.0, 0.0)
	_buffer.push(2.0, Vector3(10.0, 0.0, 0.0), 0.0, 0.0)
	var furthest: Vector3 = Vector3(10.0 + 10.0 * _buffer.max_extrapolation, 0.0, 0.0)
	for time: float in [2.5, 5.0]:
		_buffer.sample(time)
		assert_almost_eq(_buffer.position, furthest, Vector3.ONE * TOLERANCE)
		assert_eq(_buffer.velocity, Vector3.ZERO)


func test_a_single_update_is_never_carried_on() -> void:
	_buffer.push(1.0, Vector3(5.0, 0.0, 0.0), 0.0, 0.0)
	_buffer.sample(1.05)
	assert_eq(_buffer.position, Vector3(5.0, 0.0, 0.0))


func test_velocity_is_the_speed_between_the_surrounding_updates() -> void:
	_buffer.push(1.0, Vector3.ZERO, 0.0, 0.0)
	_buffer.push(1.5, Vector3(2.0, 0.0, -1.0), 0.0, 0.0)
	_buffer.sample(1.2)
	assert_almost_eq(_buffer.velocity, Vector3(4.0, 0.0, -2.0), Vector3.ONE * TOLERANCE)
	_buffer.sample(0.5)
	assert_eq(_buffer.velocity, Vector3.ZERO, "held still before the first update")


func test_flags_come_from_the_update_before_the_moment_unblended() -> void:
	_buffer.push(1.0, Vector3.ZERO, 0.0, 0.0, 3)
	_buffer.push(2.0, Vector3.ZERO, 0.0, 0.0, 12)
	_buffer.sample(1.9)
	assert_eq(_buffer.flags, 3)
	_buffer.sample(2.0)
	assert_eq(_buffer.flags, 12)
	_buffer.sample(9.0)
	assert_eq(_buffer.flags, 12)


func test_holds_the_oldest_update_before_its_time() -> void:
	_buffer.push(1.0, Vector3(3.0, 0.0, 0.0), 0.0, 0.0)
	_buffer.push(2.0, Vector3(10.0, 0.0, 0.0), 0.0, 0.0)
	_buffer.sample(0.5)
	assert_eq(_buffer.position, Vector3(3.0, 0.0, 0.0))


func test_yaw_turns_the_short_way_across_the_wrap() -> void:
	_buffer.push(1.0, Vector3.ZERO, PI - 0.1, 0.0)
	_buffer.push(2.0, Vector3.ZERO, -PI + 0.1, 0.0)
	_buffer.sample(1.5)
	assert_almost_eq(absf(wrapf(_buffer.yaw, -PI, PI)), PI, 0.001)


func test_out_of_order_updates_are_dropped() -> void:
	_buffer.push(2.0, Vector3(10.0, 0.0, 0.0), 0.0, 0.0)
	_buffer.push(1.0, Vector3(99.0, 0.0, 0.0), 0.0, 0.0)
	_buffer.push(2.0, Vector3(99.0, 0.0, 0.0), 0.0, 0.0)
	_buffer.sample(1.0)
	assert_eq(_buffer.position, Vector3(10.0, 0.0, 0.0))


func test_old_updates_are_discarded_past_capacity() -> void:
	for index: int in SnapshotInterpolator.MAX_SNAPSHOTS + 10:
		_buffer.push(float(index), Vector3(float(index), 0.0, 0.0), 0.0, 0.0)
	_buffer.sample(0.0)
	assert_eq(_buffer.position.x, 10.0, "the ten oldest updates are gone")


func test_nothing_is_a_jump_by_default() -> void:
	assert_eq(_buffer.snap_distance, INF)
	_buffer.push(1.0, Vector3.ZERO, 0.0, 0.0)
	_buffer.push(2.0, Vector3(1000.0, 0.0, 0.0), 0.0, 0.0)
	_buffer.sample(1.5)
	assert_almost_eq(_buffer.position, Vector3(500.0, 0.0, 0.0), Vector3.ONE * TOLERANCE)
	assert_false(_buffer.just_snapped(2.0))


func test_a_jump_holds_the_old_place_then_cuts_to_the_new_one_still() -> void:
	_buffer.snap_distance = 4.0
	_buffer.push(1.0, Vector3.ZERO, 0.0, 0.0, 1)
	_buffer.push(1.5, Vector3(1.0, 0.0, 0.0), 0.2, 0.1, 2)
	_buffer.push(2.0, Vector3(20.0, 0.0, 0.0), 1.0, -0.3, 4)
	_buffer.sample(1.25)
	assert_almost_eq(_buffer.position, Vector3(0.5, 0.0, 0.0), Vector3.ONE * TOLERANCE, "blends before")
	_buffer.sample(1.9)
	assert_eq(_buffer.position, Vector3(1.0, 0.0, 0.0), "holds the update before the jump")
	assert_almost_eq(_buffer.yaw, 0.2, TOLERANCE)
	assert_almost_eq(_buffer.pitch, 0.1, TOLERANCE)
	assert_eq(_buffer.flags, 2)
	assert_eq(_buffer.velocity, Vector3.ZERO)
	_buffer.sample(2.0)
	assert_eq(_buffer.position, Vector3(20.0, 0.0, 0.0), "at the jump's moment, the new place")
	assert_almost_eq(_buffer.yaw, 1.0, TOLERANCE)
	assert_eq(_buffer.flags, 4)
	assert_eq(_buffer.velocity, Vector3.ZERO)


func test_a_jump_is_never_carried_on() -> void:
	_buffer.snap_distance = 4.0
	_buffer.push(1.0, Vector3.ZERO, 0.0, 0.0)
	_buffer.push(2.0, Vector3(20.0, 0.0, 0.0), 0.0, 0.0)
	_buffer.sample(2.05)
	assert_eq(_buffer.position, Vector3(20.0, 0.0, 0.0))
	assert_eq(_buffer.velocity, Vector3.ZERO)


func test_movement_after_a_jump_blends_and_carries_on_as_usual() -> void:
	_buffer.snap_distance = 4.0
	_buffer.push(1.0, Vector3.ZERO, 0.0, 0.0)
	_buffer.push(2.0, Vector3(20.0, 0.0, 0.0), 0.0, 0.0)
	_buffer.push(3.0, Vector3(22.0, 0.0, 0.0), 0.0, 0.0)
	_buffer.sample(2.5)
	assert_almost_eq(_buffer.position, Vector3(21.0, 0.0, 0.0), Vector3.ONE * TOLERANCE)
	assert_almost_eq(_buffer.velocity, Vector3(2.0, 0.0, 0.0), Vector3.ONE * TOLERANCE)
	_buffer.sample(3.05)
	assert_almost_eq(_buffer.position, Vector3(22.1, 0.0, 0.0), Vector3.ONE * TOLERANCE)


func test_a_move_within_the_snap_distance_is_blended() -> void:
	_buffer.snap_distance = 4.0
	_buffer.push(1.0, Vector3.ZERO, 0.0, 0.0)
	_buffer.push(2.0, Vector3(3.9, 0.0, 0.0), 0.0, 0.0)
	_buffer.sample(1.5)
	assert_almost_eq(_buffer.position, Vector3(1.95, 0.0, 0.0), Vector3.ONE * TOLERANCE)
	assert_false(_buffer.just_snapped(2.0))


func test_just_snapped_is_true_once_from_the_jumps_moment() -> void:
	_buffer.snap_distance = 4.0
	_buffer.push(1.0, Vector3.ZERO, 0.0, 0.0)
	_buffer.push(2.0, Vector3(20.0, 0.0, 0.0), 0.0, 0.0)
	_buffer.push(3.0, Vector3(21.0, 0.0, 0.0), 0.0, 0.0)
	assert_false(_buffer.just_snapped(1.99), "not before the jump's moment")
	assert_true(_buffer.just_snapped(2.0))
	assert_false(_buffer.just_snapped(2.0), "only once")
	assert_false(_buffer.just_snapped(2.5))
	_buffer.push(4.0, Vector3(-10.0, 0.0, 0.0), 0.0, 0.0)
	assert_false(_buffer.just_snapped(3.9))
	assert_true(_buffer.just_snapped(4.2), "a second jump is reported too")
	assert_false(_buffer.just_snapped(5.0))


func test_updates_stamped_in_one_burst_do_not_throw_the_body_ahead() -> void:
	_buffer.push(1.0, Vector3.ZERO, 0.0, 0.0)
	_buffer.push(1.3, Vector3(2.0, 0.0, 0.0), 0.0, 0.0)
	# 7 m/s for one send interval, stamped 1 ms later.
	_buffer.push(1.301, Vector3(2.35, 0.0, 0.0), 0.0, 0.0)
	_buffer.sample(1.4)
	assert_almost_eq(_buffer.velocity.x, 7.0, TOLERANCE)
	_buffer.sample(1.8)
	assert_almost_eq(_buffer.position.x, 3.05, TOLERANCE)
