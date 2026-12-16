extends GutTest

const DELTA: float = 1.0 / 60.0
const TOLERANCE: float = 0.001
const FORWARD: Vector3 = Vector3.FORWARD

var _settings: PlayerMovementSettings
var _motor: PlayerMotor


func before_each() -> void:
	_settings = PlayerMovementSettings.new()
	_motor = PlayerMotor.new(_settings)


func _run(
	velocity: Vector3, wish: Vector3, steps: int, on_floor: bool = true, sprinting: bool = false
) -> Vector3:
	for _step: int in steps:
		velocity = _motor.step(velocity, wish, sprinting, false, on_floor, DELTA)
	return velocity


func _horizontal_speed(velocity: Vector3) -> float:
	return Vector2(velocity.x, velocity.z).length()


func test_accelerates_gradually_on_floor() -> void:
	var velocity: Vector3 = _run(Vector3.ZERO, FORWARD, 1)
	assert_almost_eq(velocity.z, -_settings.ground_acceleration * DELTA, TOLERANCE)
	assert_eq(velocity.y, 0.0)


func test_settles_at_walk_speed() -> void:
	var velocity: Vector3 = _run(Vector3.ZERO, FORWARD, 120)
	assert_almost_eq(velocity, FORWARD * _settings.walk_speed, Vector3.ONE * TOLERANCE)


func test_settles_at_sprint_speed_when_sprinting() -> void:
	var velocity: Vector3 = _run(Vector3.ZERO, FORWARD, 120, true, true)
	assert_almost_eq(_horizontal_speed(velocity), _settings.sprint_speed, TOLERANCE)


func test_slows_back_to_walk_speed_after_sprint() -> void:
	var velocity: Vector3 = _run(FORWARD * _settings.sprint_speed, FORWARD, 120)
	assert_almost_eq(_horizontal_speed(velocity), _settings.walk_speed, TOLERANCE)


func test_stops_without_input_on_floor() -> void:
	var velocity: Vector3 = _run(FORWARD * _settings.walk_speed, Vector3.ZERO, 120)
	assert_eq(velocity, Vector3.ZERO)


func test_overlong_wish_direction_does_not_exceed_speed() -> void:
	var velocity: Vector3 = _run(Vector3.ZERO, Vector3(1.0, 0.0, -1.0), 120)
	assert_almost_eq(_horizontal_speed(velocity), _settings.walk_speed, TOLERANCE)


func test_partial_wish_direction_scales_speed() -> void:
	var velocity: Vector3 = _run(Vector3.ZERO, FORWARD * 0.5, 120)
	assert_almost_eq(_horizontal_speed(velocity), _settings.walk_speed * 0.5, TOLERANCE)


func test_vertical_wish_component_is_ignored() -> void:
	var velocity: Vector3 = _run(Vector3.ZERO, Vector3(0.0, 1.0, -1.0), 120)
	assert_eq(velocity.y, 0.0)
	assert_almost_eq(_horizontal_speed(velocity), _settings.walk_speed, TOLERANCE)


func test_gravity_applies_only_in_air() -> void:
	var in_air: Vector3 = _run(Vector3.ZERO, Vector3.ZERO, 1, false)
	assert_almost_eq(in_air.y, -_settings.gravity * DELTA, TOLERANCE)
	var grounded: Vector3 = _run(Vector3.ZERO, Vector3.ZERO, 1, true)
	assert_eq(grounded.y, 0.0)


func test_air_steering_is_weaker_than_ground() -> void:
	var airborne: Vector3 = _run(Vector3.ZERO, FORWARD, 1, false)
	var grounded: Vector3 = PlayerMotor.new(_settings).step(
		Vector3.ZERO, FORWARD, false, false, true, DELTA
	)
	assert_almost_eq(airborne.z, -_settings.air_acceleration * DELTA, TOLERANCE)
	assert_lt(absf(airborne.z), absf(grounded.z))


func test_air_keeps_most_momentum_without_input() -> void:
	var start: Vector3 = FORWARD * _settings.walk_speed
	var velocity: Vector3 = _run(start, Vector3.ZERO, 30, false)
	var expected: float = _settings.walk_speed - _settings.air_deceleration * 0.5
	assert_almost_eq(_horizontal_speed(velocity), expected, TOLERANCE)


func test_jump_on_floor() -> void:
	var velocity: Vector3 = _motor.step(Vector3.ZERO, Vector3.ZERO, false, true, true, DELTA)
	assert_eq(velocity.y, _settings.jump_velocity)


func test_no_jump_in_air_once_coyote_time_has_passed() -> void:
	_run(Vector3.ZERO, Vector3.ZERO, 1, true)
	var falling: Vector3 = _run(Vector3.ZERO, Vector3.ZERO, 30, false)
	var velocity: Vector3 = _motor.step(falling, Vector3.ZERO, false, true, false, DELTA)
	assert_lt(velocity.y, falling.y)


func test_coyote_time_allows_jump_just_after_leaving_floor() -> void:
	_run(Vector3.ZERO, Vector3.ZERO, 1, true)
	var falling: Vector3 = _run(Vector3.ZERO, Vector3.ZERO, 3, false)
	var velocity: Vector3 = _motor.step(falling, Vector3.ZERO, false, true, false, DELTA)
	assert_eq(velocity.y, _settings.jump_velocity)


func test_coyote_time_does_not_allow_double_jump() -> void:
	var velocity: Vector3 = _motor.step(Vector3.ZERO, Vector3.ZERO, false, true, true, DELTA)
	velocity = _motor.step(velocity, Vector3.ZERO, false, true, false, DELTA)
	assert_lt(velocity.y, _settings.jump_velocity)


func test_jump_buffer_fires_on_landing() -> void:
	var falling: Vector3 = _run(Vector3.ZERO, Vector3.ZERO, 30, false)
	falling = _motor.step(falling, Vector3.ZERO, false, true, false, DELTA)
	assert_lt(falling.y, 0.0, "still falling after pressing jump in the air")
	var landed: Vector3 = _motor.step(falling, Vector3.ZERO, false, false, true, DELTA)
	assert_eq(landed.y, _settings.jump_velocity)


func test_jump_buffer_expires() -> void:
	var falling: Vector3 = _run(Vector3.ZERO, Vector3.ZERO, 30, false)
	falling = _motor.step(falling, Vector3.ZERO, false, true, false, DELTA)
	falling = _run(falling, Vector3.ZERO, 12, false)
	var landed: Vector3 = _motor.step(Vector3.ZERO, Vector3.ZERO, false, false, true, DELTA)
	assert_eq(landed.y, 0.0)
