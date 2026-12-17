extends GutTest

const STEP: float = Ballistics.STEP_SECONDS

var _data: WeaponData


func before_each() -> void:
	_data = WeaponFixtures.steady()
	_data.muzzle_velocity = 600.0
	_data.drag = 0.0
	_data.gravity = 0.0
	_data.max_range = 300.0


func test_without_drag_or_gravity_a_round_flies_straight_at_muzzle_speed() -> void:
	var flight: Ballistics = Ballistics.new(Vector3.FORWARD, _data)
	assert_almost_eq(flight.offset_at(0.0), Vector3.ZERO, Vector3.ONE * 0.0001)
	assert_almost_eq(flight.offset_at(0.25), Vector3.FORWARD * 150.0, Vector3.ONE * 0.01)
	assert_almost_eq(flight.velocity_at(0.25), Vector3.FORWARD * 600.0, Vector3.ONE * 0.01)


func test_gravity_drops_the_round_by_half_g_t_squared() -> void:
	_data.gravity = 9.81
	var flight: Ballistics = Ballistics.new(Vector3.FORWARD, _data)
	var time: float = 12.0 * STEP
	assert_almost_eq(flight.offset_at(time).y, -0.5 * 9.81 * time * time, 0.0005)
	assert_almost_eq(flight.offset_at(time).z, -600.0 * time, 0.01)


func test_drag_slows_the_round_as_it_flies() -> void:
	_data.drag = 0.002
	var flight: Ballistics = Ballistics.new(Vector3.FORWARD, _data)
	var early: float = flight.velocity_at(0.05).length()
	var late: float = flight.velocity_at(0.3).length()
	assert_lt(early, 600.0)
	assert_lt(late, early)
	# With drag alone, speed falls off with distance as exp(-drag * distance).
	var flown: float = flight.offset_at(0.3).length()
	assert_almost_eq(late, 600.0 * exp(-0.002 * flown), 6.0)


func test_a_round_is_spent_at_its_range_and_stays_there() -> void:
	var flight: Ballistics = Ballistics.new(Vector3.FORWARD, _data)
	assert_almost_eq(flight.get_end_time(), 0.5, 0.0001)
	assert_false(flight.is_spent(0.49))
	assert_true(flight.is_spent(0.5001))
	assert_almost_eq(flight.offset_at(0.5), Vector3.FORWARD * 300.0, Vector3.ONE * 0.01)
	assert_almost_eq(flight.offset_at(3.0), Vector3.FORWARD * 300.0, Vector3.ONE * 0.01)


func test_a_slow_round_is_spent_when_its_time_runs_out() -> void:
	_data.muzzle_velocity = 1.0
	var flight: Ballistics = Ballistics.new(Vector3.FORWARD, _data)
	assert_almost_eq(flight.get_end_time(), Ballistics.MAX_FLIGHT_SECONDS, STEP)


func test_the_path_is_the_same_however_it_is_stepped_through() -> void:
	_data.gravity = 9.81
	_data.drag = 0.0015
	var direction: Vector3 = Vector3(0.2, 0.1, -1.0).normalized()
	var by_tick: Ballistics = Ballistics.new(direction, _data)
	var by_frame: Ballistics = Ballistics.new(direction, _data)
	# One peer asks in 60 Hz steps, another at an uneven frame rate.
	var time: float = 0.0
	while time < 0.4:
		by_tick.offset_at(time)
		time += STEP
	for sample: float in [0.37, 0.011, 0.2, 0.123, 0.4]:
		assert_eq(by_frame.offset_at(sample), by_tick.offset_at(sample))


func test_path_between_two_times_joins_up_and_follows_the_steps() -> void:
	_data.gravity = 9.81
	var flight: Ballistics = Ballistics.new(Vector3.FORWARD, _data)
	var from: float = 0.4 * STEP
	var to: float = 2.6 * STEP
	var points: PackedVector3Array = flight.path_between(from, to)
	assert_eq(points.size(), 4, "start, two step points, end")
	assert_eq(points[0], flight.offset_at(from))
	assert_eq(points[1], flight.offset_at(STEP))
	assert_eq(points[2], flight.offset_at(2.0 * STEP))
	assert_eq(points[3], flight.offset_at(to))

	var within: PackedVector3Array = flight.path_between(0.1 * STEP, 0.6 * STEP)
	assert_eq(within.size(), 2, "inside one step there is one straight piece")


func test_path_stops_where_the_round_is_spent() -> void:
	var flight: Ballistics = Ballistics.new(Vector3.FORWARD, _data)
	var points: PackedVector3Array = flight.path_between(0.49, 2.0)
	assert_almost_eq(points[points.size() - 1], Vector3.FORWARD * 300.0, Vector3.ONE * 0.01)
	var after: PackedVector3Array = flight.path_between(1.0, 2.0)
	assert_eq(after.size(), 2)
	assert_almost_eq(after[0], after[1], Vector3.ONE * 0.0001, "it has stopped moving")


func test_zeroed_barrel_brings_the_round_back_onto_the_sight_line() -> void:
	_data.gravity = 9.81
	_data.drag = 0.0015
	_data.muzzle_velocity = 880.0
	_data.zero_range = 100.0
	assert_gt(Ballistics.zero_angle(_data), 0.0)
	var aim: Vector3 = Vector3.FORWARD
	var flight: Ballistics = Ballistics.new(Ballistics.launch_direction(aim, _data), _data)
	var time: float = 0.0
	var offset: Vector3 = Vector3.ZERO
	var highest: float = 0.0
	while -offset.z < 100.0:
		time += 0.001
		offset = flight.offset_at(time)
		highest = maxf(highest, offset.y)
	assert_almost_eq(offset.y, 0.0, 0.005, "on the sight line at the zero range")
	assert_between(highest, 0.005, 0.05, "a little above it on the way there")
	assert_lt(flight.offset_at(time * 2.0).y, -0.05, "and below it further out")


func test_no_zero_range_leaves_the_barrel_on_the_sight_line() -> void:
	_data.gravity = 9.81
	_data.zero_range = 0.0
	assert_eq(Ballistics.launch_direction(Vector3.FORWARD, _data), Vector3.FORWARD)


func test_zeroing_copes_with_aiming_straight_up() -> void:
	_data.gravity = 9.81
	_data.zero_range = 100.0
	assert_eq(Ballistics.launch_direction(Vector3.UP, _data), Vector3.UP)
