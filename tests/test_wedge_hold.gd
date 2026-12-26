extends GutTest
## Telling a body that solids hold from one that falls (WedgeHold), and what
## the motor makes of it, without a scene.

const DELTA: float = 1.0 / 60.0

var _settings: PlayerMovementSettings
var _hold: WedgeHold


func before_each() -> void:
	_settings = PlayerMovementSettings.new()
	_hold = WedgeHold.new(_settings)


## Seconds until a body that falls at `speed` m/s, faster and faster, and moves
## by `moved` m a step is taken to be stuck; INF if it is not in 3 s.
func _seconds_until_stuck(speed: float, moved: Callable) -> float:
	for step: int in roundi(3.0 / DELTA):
		speed += _settings.gravity * DELTA
		var wanted: Vector3 = Vector3.DOWN * speed * DELTA
		if _hold.went(wanted, moved.call(step, wanted), DELTA):
			return (step + 1) * DELTA
	return INF


func test_a_body_that_does_not_move_is_stuck_after_the_time_set() -> void:
	var seconds: float = _seconds_until_stuck(0.0, func(_s: int, _w: Vector3) -> Vector3:
		return Vector3.ZERO)
	assert_almost_eq(seconds, _settings.wedge_seconds, DELTA * 1.5)


func test_one_that_falls_or_jumps_never_is() -> void:
	for speed: float in [-_settings.get_jump_speed(), 0.0, 20.0]:
		_hold.look_again()
		var seconds: float = _seconds_until_stuck(speed, func(_s: int, wanted: Vector3) -> Vector3:
			return wanted)
		assert_eq(seconds, INF, "falling at %.1f m/s to begin with" % speed)


func test_one_that_a_wall_stops_only_sideways_is_not() -> void:
	var way: Vector3 = Vector3(0.0, -0.05, 0.0)
	for _step: int in 60:
		assert_false(_hold.went(way, way + Vector3(0.003, 0.0, 0.001), DELTA))


func test_one_that_rattles_between_the_faces_is() -> void:
	var seconds: float = _seconds_until_stuck(0.0, func(step: int, _w: Vector3) -> Vector3:
		return [Vector3(0.0, 0.3, 0.0), Vector3(0.0, -0.05, 0.0), Vector3(0.0, -0.25, 0.0)][step % 3])
	assert_lt(seconds, 1.5)


func test_a_moment_against_an_edge_is_forgotten_again() -> void:
	var way: Vector3 = Vector3.DOWN * 0.1
	for _time: int in 10:
		for _step: int in 6:
			assert_false(_hold.went(way, Vector3.ZERO, DELTA))
		for _step: int in 8:
			assert_false(_hold.went(way, way, DELTA))


func test_it_keeps_the_speed_at_which_the_fall_was_stopped() -> void:
	_hold.went(Vector3.DOWN * 5.0 * DELTA, Vector3.DOWN * 5.0 * DELTA, DELTA)
	_seconds_until_stuck(5.0, func(_s: int, _w: Vector3) -> Vector3: return Vector3.ZERO)
	assert_almost_eq(_hold.caught_speed, 5.0, 0.001)


func test_the_way_out_is_gone_at_no_more_than_its_speed_and_all_of_it() -> void:
	var way: Vector3 = Vector3(0.1, 0.03, -0.07)
	_hold.ease_out(way)
	var gone: Vector3 = Vector3.ZERO
	var steps: int = 0
	while _hold.is_easing_out() and steps < 100:
		var step: Vector3 = _hold.next_ease(DELTA)
		assert_lte(step.length(), _settings.wedge_ease_speed * DELTA + 0.00001)
		gone += step
		steps += 1
	assert_almost_eq(gone, way, Vector3.ONE * 0.0001)
	assert_almost_eq(steps * DELTA, way.length() / _settings.wedge_ease_speed, DELTA * 1.5)


func test_the_nearest_way_out_is_looked_at_first_and_up_last() -> void:
	var ways: Array[Vector3] = WedgeProbe.ways_out(0.4, Vector3.ZERO, _settings.wedge_climb_height)
	assert_almost_eq(ways[0], Vector3.UP * WedgeProbe.OFF_GROUND, Vector3.ONE * 0.0001)
	for way: Vector3 in ways:
		assert_lte(Vector2(way.x, way.z).length(), 0.4001, "never through a wall")
		assert_lte(way.y, _settings.wedge_climb_height + 0.0001)
	var aside: int = ways.find_custom(func(way: Vector3) -> bool: return way.x > 0.38)
	var up: int = ways.find_custom(func(way: Vector3) -> bool: return way.y > 0.29)
	assert_lt(aside, up)


func test_of_two_as_near_the_one_it_wants_comes_first() -> void:
	for wish: Vector3 in [Vector3.RIGHT, Vector3.FORWARD]:
		var ways: Array[Vector3] = WedgeProbe.ways_out(0.4, wish, 0.0)
		var aside: int = ways.find_custom(
			func(way: Vector3) -> bool: return Vector2(way.x, way.z).length() > 0.01
		)
		assert_almost_eq(ways[aside].normalized().dot(wish), 1.0, 0.1)


## What the motor takes for the landing of a body that fell at `caught` m/s
## and has asked to fall for `seconds` since.
func _landing(caught: float, seconds: float, is_wedged: bool) -> float:
	var motor: PlayerMotor = PlayerMotor.new(_settings)
	var input: MotorInput = MotorInput.new()
	input.on_floor = false
	var velocity: Vector3 = Vector3.DOWN * caught
	for _step: int in roundi(seconds / DELTA):
		velocity = motor.step(velocity, input, DELTA)
	input.on_floor = true
	input.is_wedged = is_wedged
	input.caught_speed = caught
	velocity = motor.step(velocity, input, DELTA)
	assert_eq(velocity.y, 0.0)
	assert_true(motor.state.on_floor)
	return motor.state.landing_speed


func test_a_fall_that_never_happened_is_no_landing() -> void:
	assert_almost_eq(_landing(0.4, 3.0, true), 0.4, 0.001)
	assert_almost_eq(_landing(5.0, 0.25, true), 5.0, 0.001, "the one before it was")
	assert_gt(_landing(0.4, 1.0, false), 9.0, "and any other is as hard as it was")


func test_a_held_body_walks_and_jumps_like_any_on_a_floor() -> void:
	var motor: PlayerMotor = PlayerMotor.new(_settings)
	var input: MotorInput = MotorInput.new()
	input.is_wedged = true
	input.wish_direction = Vector3.RIGHT
	var velocity: Vector3 = motor.step(Vector3.ZERO, input, DELTA)
	assert_almost_eq(velocity.x, _settings.acceleration * DELTA, 0.01)
	input.jump_pressed = true
	assert_almost_eq(motor.step(velocity, input, DELTA).y, _settings.get_jump_speed(), 0.001)
