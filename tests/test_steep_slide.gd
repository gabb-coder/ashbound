extends GutTest
## Ground too steep to stand on, in the movement model alone: no scene, no
## physics body.

const DELTA: float = 1.0 / 60.0
const TOLERANCE: float = 0.001
const SECOND: int = 60

var _settings: PlayerMovementSettings
var _motor: PlayerMotor
var _input: MotorInput


func before_each() -> void:
	_settings = load("res://src/player/default_movement_settings.tres")
	_motor = PlayerMotor.new(_settings)
	_input = MotorInput.new()


## A face of `degrees` that falls away toward +x.
func _face(degrees: float) -> Vector3:
	return Vector3.UP.rotated(Vector3.FORWARD, deg_to_rad(degrees))


func _on_face(degrees: float) -> void:
	_input.on_floor = false
	_input.steep_normal = _face(degrees)


func _on_flat() -> void:
	_input.on_floor = true
	_input.steep_normal = Vector3.ZERO


func _run(velocity: Vector3, steps: int) -> Vector3:
	for _step: int in steps:
		velocity = _motor.step(velocity, _input, DELTA)
	return velocity


func test_it_starts_to_slide_at_the_pull_less_the_friction() -> void:
	_on_face(50.0)
	var velocity: Vector3 = _run(Vector3.ZERO, 1)
	var slope: float = deg_to_rad(50.0)
	var expected: float = _settings.gravity * (sin(slope) - _settings.steep_friction * cos(slope))
	assert_almost_eq(velocity.length(), expected * DELTA, TOLERANCE)
	assert_almost_eq(velocity.dot(_input.steep_normal), 0.0, TOLERANCE, "along the face")
	assert_lt(velocity.y, 0.0)
	assert_gt(velocity.x, 0.0)


func test_every_face_it_can_meet_starts_a_slide_that_settles_at_the_same_speed() -> void:
	var steepest: float = _settings.steepest_slide_angle_degrees
	for degrees: float in [_settings.max_floor_angle_degrees + 0.1, 45.0, 60.0, steepest]:
		_on_face(degrees)
		var velocity: Vector3 = _run(Vector3.ZERO, 1)
		assert_gt(velocity.length(), 0.0, "%.1f degrees does not hold it" % degrees)
		velocity = _run(velocity, 20 * SECOND)
		assert_between(velocity.length(), 0.0, _settings.steep_slide_speed + TOLERANCE)
	assert_almost_eq(
		_run(Vector3.ZERO, 20 * SECOND).length(), _settings.steep_slide_speed, 0.05
	)


func test_it_settles_at_the_same_speed_whatever_the_tick_rate() -> void:
	_on_face(55.0)
	for rate: int in [30, 60, 144]:
		var velocity: Vector3 = Vector3.ZERO
		for _step: int in 20 * rate:
			velocity = SteepSlide.step(velocity, _input, _settings, 1.0 / rate)
		assert_almost_eq(velocity.length(), _settings.steep_slide_speed, 0.02, "%d Hz" % rate)


func test_a_fall_onto_a_face_is_braked_no_harder_than_a_body_can_bear() -> void:
	_on_face(60.0)
	var velocity: Vector3 = _run(_input.steep_normal.cross(Vector3.FORWARD) * -25.0, 1)
	var before: float = velocity.length()
	velocity = _run(velocity, 1)
	var loss: float = (before - velocity.length()) / DELTA
	assert_between(loss, 0.0, _settings.steep_slide_braking + TOLERANCE)
	velocity = _run(velocity, 10 * SECOND)
	assert_almost_eq(velocity.length(), _settings.steep_slide_speed, 0.05)


func test_pushing_up_the_face_does_not_climb_it() -> void:
	_on_face(45.0)
	_input.wish_direction = Vector3.LEFT
	_input.wants_sprint = true
	var pushing: Vector3 = _run(Vector3.ZERO, SECOND)
	_input.wish_direction = Vector3.ZERO
	_motor = PlayerMotor.new(_settings)
	assert_almost_eq(pushing, _run(Vector3.ZERO, SECOND), Vector3.ONE * TOLERANCE)
	assert_lt(pushing.y, 0.0)


func test_a_run_at_the_face_is_lost_to_it() -> void:
	_on_face(60.0)
	var velocity: Vector3 = Vector3.LEFT * _settings.sprint_speed
	var height: float = 0.0
	for _step: int in 3 * SECOND:
		velocity = _motor.step(velocity, _input, DELTA)
		height = maxf(height, height + velocity.y * DELTA)
	assert_lt(height, 0.5, "it gets no higher than its run carries it")
	assert_lt(velocity.y, 0.0)


func test_it_can_lean_across_the_face() -> void:
	_on_face(50.0)
	_input.wish_direction = Vector3.BACK
	var velocity: Vector3 = _run(Vector3.ZERO, SECOND)
	assert_gt(velocity.z, 0.5)
	assert_lt(velocity.y, 0.0)
	assert_almost_eq(velocity.dot(_input.steep_normal), 0.0, TOLERANCE)


func test_no_jump_from_a_face_but_one_just_after_leaving_a_floor() -> void:
	_run(Vector3.ZERO, 1)
	_on_face(50.0)
	_run(Vector3.ZERO, ceili(_settings.coyote_time / DELTA) + 1)
	_input.jump_pressed = true
	assert_lt(_run(Vector3.ZERO, 1).y, 0.0)

	_motor = PlayerMotor.new(_settings)
	_on_flat()
	_input.jump_pressed = false
	_run(Vector3.ZERO, 1)
	_on_face(50.0)
	_input.jump_pressed = true
	assert_almost_eq(_run(Vector3.ZERO, 1).y, _settings.get_jump_speed(), TOLERANCE)


func test_it_is_down_on_its_side_after_a_moment_and_up_after_another() -> void:
	_run(Vector3.ZERO, 1)
	_on_face(50.0)
	var wait: int = ceili(_settings.steep_slide_seconds / DELTA)
	_run(Vector3.ZERO, wait - 2)
	assert_eq(_motor.stance.kind, PlayerStance.Kind.STAND, "a bump does not put it down")
	_run(Vector3.ZERO, 3)
	assert_eq(_motor.state.stance, PlayerStance.Kind.SLIDE, "and other peers see it")
	assert_true(_motor.state.on_floor, "something holds it")
	_on_flat()
	_run(Vector3.ZERO, wait - 2)
	assert_eq(_motor.stance.kind, PlayerStance.Kind.SLIDE)
	_run(Vector3.ZERO, SECOND)
	assert_eq(_motor.stance.kind, PlayerStance.Kind.STAND)


func test_a_downed_body_slides_and_stays_down() -> void:
	_motor.stance.set_downed(true)
	_run(Vector3.ZERO, SECOND)
	_on_face(50.0)
	var velocity: Vector3 = _run(Vector3.ZERO, 3 * SECOND)
	assert_gt(velocity.length(), 2.0)
	assert_eq(_motor.stance.kind, PlayerStance.Kind.DOWNED)


func test_landing_on_a_face_counts_only_what_goes_into_it() -> void:
	_input.on_floor = false
	var velocity: Vector3 = _run(Vector3.ZERO, SECOND)
	_on_face(60.0)
	_run(velocity, 1)
	var into: float = -velocity.dot(_input.steep_normal)
	assert_almost_eq(_motor.state.landing_speed, into, TOLERANCE)
	assert_lt(into, -velocity.y)
	_run(velocity, 1)
	assert_eq(_motor.state.landing_speed, 0.0, "once")


func test_the_foot_of_a_face_is_met_with_what_goes_into_the_floor() -> void:
	_on_face(50.0)
	var velocity: Vector3 = _run(Vector3.ZERO, 5 * SECOND)
	_on_flat()
	_run(Vector3(velocity.x, 0.0, velocity.z), 1)
	assert_almost_eq(_motor.state.landing_speed, -velocity.y, TOLERANCE)


func test_a_body_put_somewhere_else_is_in_the_middle_of_nothing() -> void:
	_on_face(50.0)
	_run(Vector3.ZERO, SECOND)
	assert_eq(_motor.stance.kind, PlayerStance.Kind.SLIDE)
	_motor.reset()
	_on_flat()
	_run(Vector3.ZERO, 1)
	assert_ne(_motor.stance.kind, PlayerStance.Kind.SLIDE)
	assert_eq(_motor.state.landing_speed, 0.0, "it did not land")

	_motor.begin_vault(1.0, Vector3.FORWARD)
	assert_true(_motor.is_vaulting())
	_motor.reset()
	assert_false(_motor.is_vaulting())
	assert_eq(_run(Vector3.ZERO, 1), Vector3.ZERO)
	assert_ne(_motor.stance.kind, PlayerStance.Kind.VAULT)


func test_a_downed_body_put_somewhere_else_is_still_down() -> void:
	_motor.stance.set_downed(true)
	_run(Vector3.ZERO, SECOND)
	_motor.reset()
	_run(Vector3.ZERO, 1)
	assert_eq(_motor.stance.kind, PlayerStance.Kind.DOWNED)
