extends GutTest
## The movement model on its own: no scene, no physics body.

const DELTA: float = 1.0 / 60.0
const TOLERANCE: float = 0.001
const FORWARD: Vector3 = Vector3.FORWARD
const BACK: Vector3 = Vector3.BACK
const RIGHT: Vector3 = Vector3.RIGHT
const SECOND: int = 60

var _settings: PlayerMovementSettings
var _motor: PlayerMotor
var _input: MotorInput


func before_each() -> void:
	_settings = PlayerMovementSettings.new()
	_motor = PlayerMotor.new(_settings)
	_input = MotorInput.new()
	_input.facing = FORWARD


func _run(velocity: Vector3, steps: int) -> Vector3:
	for _step: int in steps:
		velocity = _motor.step(velocity, _input, DELTA)
		_input.jump_pressed = false
	return velocity


func _walk(wish: Vector3, steps: int, velocity: Vector3 = Vector3.ZERO) -> Vector3:
	_input.wish_direction = wish
	return _run(velocity, steps)


func _speed(velocity: Vector3) -> float:
	return Vector2(velocity.x, velocity.z).length()


## Physics steps until the horizontal speed first reaches `speed`.
func _steps_to_reach(speed: float, limit: int = 10 * SECOND) -> int:
	var velocity: Vector3 = Vector3.ZERO
	for step: int in limit:
		velocity = _motor.step(velocity, _input, DELTA)
		if _speed(velocity) >= speed - TOLERANCE:
			return step + 1
	return limit


func test_pushes_off_at_the_standing_acceleration() -> void:
	var velocity: Vector3 = _walk(FORWARD, 1)
	assert_almost_eq(velocity.z, -_settings.acceleration * DELTA, TOLERANCE)
	assert_eq(velocity.y, 0.0)


func test_acceleration_eases_off_near_walking_pace() -> void:
	var early: Vector3 = _walk(FORWARD, 1)
	var late_before: Vector3 = _walk(FORWARD, 15, early)
	var late_after: Vector3 = _walk(FORWARD, 1, late_before)
	assert_lt(_speed(late_after) - _speed(late_before), _speed(early), "less gain per step")
	assert_lt(_speed(late_after), _settings.walk_speed, "still building")


func test_settles_exactly_at_walk_speed() -> void:
	var velocity: Vector3 = _walk(FORWARD, 2 * SECOND)
	assert_almost_eq(velocity, FORWARD * _settings.walk_speed, Vector3.ONE * TOLERANCE)


func test_reaching_walk_speed_takes_a_human_amount_of_time() -> void:
	_input.wish_direction = FORWARD
	var seconds: float = _steps_to_reach(_settings.walk_speed) * DELTA
	assert_between(seconds, 0.25, 0.6)


func test_stopping_sheds_speed_at_the_braking_rate() -> void:
	var walking: Vector3 = _walk(FORWARD, 2 * SECOND)
	var braking: Vector3 = _walk(Vector3.ZERO, 1, walking)
	assert_almost_eq(_speed(braking), _settings.walk_speed - _settings.braking * DELTA, TOLERANCE)
	var stopped: Vector3 = _walk(Vector3.ZERO, SECOND, braking)
	assert_eq(stopped, Vector3.ZERO)


func test_reversing_brakes_to_a_stop_before_pushing_off() -> void:
	var velocity: Vector3 = _walk(FORWARD, 2 * SECOND)
	velocity = _walk(BACK, 1, velocity)
	assert_almost_eq(velocity.z, -(_settings.walk_speed - _settings.braking * DELTA), TOLERANCE)
	var saw_standstill: bool = false
	for _step: int in SECOND:
		velocity = _walk(BACK, 1, velocity)
		saw_standstill = saw_standstill or is_zero_approx(velocity.z)
	assert_true(saw_standstill, "passes through a standstill, no instant flip")
	assert_gt(velocity.z, 0.0, "now moving backwards")


func test_turning_sheds_sideways_momentum_at_the_grip_rate() -> void:
	var velocity: Vector3 = _walk(FORWARD, 2 * SECOND)
	_input.facing = RIGHT
	velocity = _walk(RIGHT, 1, velocity)
	assert_almost_eq(-velocity.z, _settings.walk_speed - _settings.turn_grip * DELTA, TOLERANCE)
	assert_gt(velocity.x, 0.0, "already building speed the new way")


func test_backward_and_sideways_are_slower_than_forward() -> void:
	var back: Vector3 = _walk(BACK, 2 * SECOND)
	assert_almost_eq(back.z, _settings.walk_speed * _settings.backward_speed_scale, TOLERANCE)
	before_each()
	var strafe: Vector3 = _walk(RIGHT, 2 * SECOND)
	assert_almost_eq(strafe.x, _settings.walk_speed * _settings.strafe_speed_scale, TOLERANCE)


func test_overlong_wish_direction_does_not_exceed_speed() -> void:
	var velocity: Vector3 = _walk(FORWARD * 5.0, 2 * SECOND)
	assert_almost_eq(_speed(velocity), _settings.walk_speed, TOLERANCE)


func test_partial_wish_direction_scales_speed() -> void:
	var velocity: Vector3 = _walk(FORWARD * 0.5, 2 * SECOND)
	assert_almost_eq(_speed(velocity), _settings.walk_speed * 0.5, TOLERANCE)


func test_sprint_builds_slowly_above_walking_pace() -> void:
	_input.wish_direction = FORWARD
	_input.wants_sprint = true
	var to_walk: int = _steps_to_reach(_settings.walk_speed)
	before_each()
	_input.wish_direction = FORWARD
	_input.wants_sprint = true
	var to_sprint: int = _steps_to_reach(_settings.sprint_speed)
	assert_gt((to_sprint - to_walk) * DELTA, 0.4, "the run-up takes time")
	assert_eq(_motor.state.stance, PlayerStance.Kind.SPRINT)
	var settled: Vector3 = _run(FORWARD * _settings.sprint_speed, SECOND)
	assert_almost_eq(_speed(settled), _settings.sprint_speed, TOLERANCE)


func test_sprint_needs_forward_input() -> void:
	_input.wants_sprint = true
	var velocity: Vector3 = _walk(BACK, 3 * SECOND)
	assert_almost_eq(velocity.z, _settings.walk_speed * _settings.backward_speed_scale, TOLERANCE)
	assert_eq(_motor.state.stance, PlayerStance.Kind.STAND)


func test_letting_go_of_sprint_eases_back_to_walking_pace() -> void:
	_input.wants_sprint = true
	var velocity: Vector3 = _walk(FORWARD, 3 * SECOND)
	_input.wants_sprint = false
	velocity = _walk(FORWARD, 1, velocity)
	assert_almost_eq(_speed(velocity), _settings.sprint_speed - _settings.braking * DELTA, TOLERANCE)
	velocity = _walk(FORWARD, SECOND, velocity)
	assert_almost_eq(_speed(velocity), _settings.walk_speed, TOLERANCE)


func test_crouching_slows_to_crouch_speed() -> void:
	_input.wants_crouch = true
	var velocity: Vector3 = _walk(FORWARD, 2 * SECOND)
	assert_almost_eq(_speed(velocity), _settings.crouch_speed, TOLERANCE)
	assert_eq(_motor.state.stance, PlayerStance.Kind.CROUCH)
	assert_almost_eq(_motor.state.crouch_amount, 1.0, TOLERANCE)


func test_aiming_slows_movement() -> void:
	_input.aim_amount = 1.0
	var velocity: Vector3 = _walk(FORWARD, 2 * SECOND)
	assert_almost_eq(_speed(velocity), _settings.walk_speed * _settings.aim_speed_scale, TOLERANCE)


func test_slopes_change_speed() -> void:
	var slope_sine: float = 0.342
	# Facing -Z up a slope that rises towards -Z: the normal leans back to +Z.
	_input.floor_normal = Vector3(0.0, sqrt(1.0 - slope_sine * slope_sine), slope_sine)
	var uphill: Vector3 = _walk(FORWARD, 2 * SECOND)
	var expected_up: float = _settings.walk_speed * (1.0 - _settings.uphill_penalty * slope_sine)
	assert_almost_eq(_speed(uphill), expected_up, TOLERANCE)
	before_each()
	_input.floor_normal = Vector3(0.0, sqrt(1.0 - slope_sine * slope_sine), -slope_sine)
	var downhill: Vector3 = _walk(FORWARD, 2 * SECOND)
	var expected_down: float = _settings.walk_speed * (1.0 + _settings.downhill_bonus * slope_sine)
	assert_almost_eq(_speed(downhill), expected_down, TOLERANCE)


func test_vertical_wish_component_changes_nothing_on_the_floor() -> void:
	var velocity: Vector3 = _walk(Vector3(0.0, 1.0, 0.0), 10)
	assert_eq(velocity, Vector3.ZERO)


func test_gravity_applies_only_in_air() -> void:
	assert_eq(_walk(Vector3.ZERO, 1).y, 0.0)
	_input.on_floor = false
	assert_almost_eq(_walk(Vector3.ZERO, 1).y, -_settings.gravity * DELTA, TOLERANCE)


func test_air_steering_is_weak_and_capped() -> void:
	_input.on_floor = false
	var velocity: Vector3 = _walk(FORWARD, 1)
	assert_almost_eq(_speed(velocity), _settings.air_acceleration * DELTA, TOLERANCE)
	velocity = _walk(FORWARD, 5 * SECOND, velocity)
	assert_lte(_speed(velocity), _settings.air_steer_speed + TOLERANCE)


func test_air_keeps_most_momentum_without_input() -> void:
	_input.on_floor = false
	var start: Vector3 = FORWARD * _settings.walk_speed
	var velocity: Vector3 = _walk(Vector3.ZERO, SECOND / 2, start)
	var kept: float = _speed(velocity) / _settings.walk_speed
	assert_almost_eq(kept, exp(-_settings.air_drag * 0.5), 0.01)


func test_air_steering_cannot_add_to_running_speed() -> void:
	_input.on_floor = false
	var start: Vector3 = FORWARD * _settings.sprint_speed
	var velocity: Vector3 = _walk(FORWARD, 1, start)
	assert_lt(_speed(velocity), _settings.sprint_speed)


func test_jump_reaches_the_configured_height() -> void:
	_input.jump_pressed = true
	var velocity: Vector3 = _walk(Vector3.ZERO, 1)
	assert_almost_eq(velocity.y, sqrt(2.0 * _settings.gravity * _settings.jump_height), TOLERANCE)
	_input.on_floor = false
	var height: float = velocity.y * DELTA
	var apex: float = height
	for _step: int in SECOND:
		velocity = _run(velocity, 1)
		height += velocity.y * DELTA
		apex = maxf(apex, height)
	assert_almost_eq(apex, _settings.jump_height, 0.05)


func test_no_jump_in_air_once_coyote_time_has_passed() -> void:
	_walk(Vector3.ZERO, 1)
	_input.on_floor = false
	var velocity: Vector3 = _run(Vector3.ZERO, 12)
	_input.jump_pressed = true
	assert_lt(_run(velocity, 1).y, 0.0)


func test_coyote_time_allows_jump_just_after_leaving_floor() -> void:
	_walk(Vector3.ZERO, 1)
	_input.on_floor = false
	var velocity: Vector3 = _run(Vector3.ZERO, 3)
	_input.jump_pressed = true
	assert_almost_eq(_run(velocity, 1).y, _settings.get_jump_speed(), TOLERANCE)


func test_coyote_time_does_not_allow_double_jump() -> void:
	_input.jump_pressed = true
	var velocity: Vector3 = _walk(Vector3.ZERO, 1)
	_input.on_floor = false
	_input.jump_pressed = true
	assert_lt(_run(velocity, 1).y, _settings.get_jump_speed())


func test_jump_buffer_fires_on_landing() -> void:
	_input.on_floor = false
	_input.jump_pressed = true
	var velocity: Vector3 = _walk(Vector3.ZERO, 3, Vector3(0.0, -2.0, 0.0))
	assert_lt(velocity.y, 0.0, "still falling")
	_input.on_floor = true
	assert_almost_eq(_run(velocity, 1).y, _settings.get_jump_speed(), TOLERANCE)


func test_jump_buffer_expires() -> void:
	_input.on_floor = false
	_input.jump_pressed = true
	var velocity: Vector3 = _walk(Vector3.ZERO, 12)
	_input.on_floor = true
	assert_eq(_run(velocity, 1).y, 0.0)


func test_cannot_jump_with_no_room_to_stand() -> void:
	_input.wants_crouch = true
	_walk(Vector3.ZERO, SECOND)
	_input.can_stand = false
	_input.jump_pressed = true
	assert_eq(_run(Vector3.ZERO, 1).y, 0.0)


## Falls for `steps`, then touches down. Returns the velocity after landing.
func _fall_and_land(start: Vector3, steps: int) -> Vector3:
	_input.on_floor = false
	var velocity: Vector3 = _walk(Vector3.ZERO, steps, start)
	_input.on_floor = true
	return _run(velocity, 1)


func test_hard_landing_costs_speed_and_is_reported_once() -> void:
	var running: Vector3 = FORWARD * _settings.walk_speed
	var fall_steps: int = ceili(_settings.hard_landing_speed / _settings.gravity / DELTA) + 1
	var landed: Vector3 = _fall_and_land(running, fall_steps)
	assert_gte(_motor.state.landing_speed, _settings.hard_landing_speed)
	var carried: float = _settings.walk_speed * exp(-_settings.air_drag * fall_steps * DELTA)
	assert_lt(_speed(landed), carried * (1.0 - _settings.landing_speed_loss) + 0.05)
	_run(landed, 1)
	assert_eq(_motor.state.landing_speed, 0.0, "only on the step it lands")


func test_soft_landing_costs_no_speed() -> void:
	var running: Vector3 = FORWARD * _settings.walk_speed
	_input.wish_direction = FORWARD
	_input.on_floor = false
	var velocity: Vector3 = _run(running, 5)
	var before: float = _speed(velocity)
	_input.on_floor = true
	velocity = _run(velocity, 1)
	assert_gt(_motor.state.landing_speed, 0.0)
	assert_gte(_speed(velocity), before - TOLERANCE)


func test_stride_follows_distance_walked_and_holds_in_the_air() -> void:
	_walk(FORWARD, 2 * SECOND)
	var phase: float = _motor.state.stride_phase
	assert_gt(phase, 0.0)
	assert_gt(_motor.state.step_count, 2, "several footfalls in two seconds")
	_input.on_floor = false
	_run(FORWARD * _settings.walk_speed, 10)
	assert_eq(_motor.state.stride_phase, phase)
	_input.on_floor = true
	_walk(Vector3.ZERO, SECOND)
	var stopped: float = _motor.state.stride_phase
	_run(Vector3.ZERO, 10)
	assert_eq(_motor.state.stride_phase, stopped, "no steps while standing still")


func _sprint_then_crouch() -> Vector3:
	_input.wants_sprint = true
	var velocity: Vector3 = _walk(FORWARD, 3 * SECOND)
	_input.wants_crouch = true
	return _run(velocity, 1)


func test_crouching_at_a_sprint_starts_a_slide_that_loses_speed() -> void:
	var velocity: Vector3 = _sprint_then_crouch()
	assert_eq(_motor.state.stance, PlayerStance.Kind.SLIDE)
	assert_almost_eq(
		_speed(velocity), _settings.sprint_speed - _settings.slide_friction * DELTA, TOLERANCE
	)
	velocity = _run(velocity, 2 * SECOND)
	assert_eq(_motor.state.stance, PlayerStance.Kind.CROUCH, "the slide ran out")
	assert_lte(_speed(velocity), _settings.slide_end_speed + TOLERANCE)


func test_slide_keeps_its_heading_against_input() -> void:
	var velocity: Vector3 = _sprint_then_crouch()
	velocity = _walk(BACK, 5, velocity)
	assert_lt(velocity.z, -4.0, "still travelling forward")


func test_slide_gains_speed_downhill() -> void:
	var velocity: Vector3 = _sprint_then_crouch()
	_input.floor_normal = Vector3(0.0, 0.8, -0.6)
	var faster: Vector3 = _run(velocity, 1)
	assert_gt(_speed(faster), _speed(velocity))


func test_crouching_at_a_walk_does_not_slide() -> void:
	var velocity: Vector3 = _walk(FORWARD, 2 * SECOND)
	_input.wants_crouch = true
	_run(velocity, 1)
	assert_eq(_motor.state.stance, PlayerStance.Kind.CROUCH)
