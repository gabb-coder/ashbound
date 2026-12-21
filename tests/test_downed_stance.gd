extends GutTest
## The downed posture and crawl on their own: no scene, no physics body.

const DELTA: float = 1.0 / 60.0
const TOLERANCE: float = 0.001
const DOWNED: PlayerStance.Kind = PlayerStance.Kind.DOWNED
## The numbers the other postures had before DOWNED existed. Other peers
## read them off the wire, so they must not move.
const EARLIER_VALUES: Dictionary[String, int] = {
	"STAND": 0, "CROUCH": 1, "SPRINT": 2, "SLIDE": 3, "VAULT": 4,
}

var _settings: PlayerMovementSettings
var _stance: PlayerStance
var _input: MotorInput


func before_each() -> void:
	_settings = PlayerMovementSettings.new()
	_stance = PlayerStance.new(_settings)
	_input = MotorInput.new()
	_input.wish_direction = Vector3.FORWARD


func _run(seconds: float, speed: float = 0.0) -> void:
	for _step: int in roundi(seconds / DELTA):
		_stance.update(_input, speed, DELTA)


func test_downed_comes_last_and_leaves_the_other_values_alone() -> void:
	for kind_name: String in EARLIER_VALUES:
		assert_eq(PlayerStance.Kind[kind_name], EARLIER_VALUES[kind_name], kind_name)
	assert_eq(int(DOWNED), EARLIER_VALUES.size())
	assert_eq(PlayerStance.Kind.size(), EARLIER_VALUES.size() + 1)


func test_settings_are_human_scale() -> void:
	assert_almost_eq(_settings.downed_height, 0.6, TOLERANCE)
	assert_almost_eq(_settings.downed_eye_height, 0.45, TOLERANCE)
	assert_almost_eq(_settings.downed_seconds, 0.6, TOLERANCE)
	assert_almost_eq(_settings.crawl_speed, 0.6, TOLERANCE)
	assert_lt(_settings.downed_eye_height, _settings.downed_height, "eyes inside the collider")


func test_going_down_takes_downed_seconds_and_input_changes_nothing() -> void:
	_stance.set_downed(true)
	assert_eq(_stance.kind, DOWNED)
	assert_true(_stance.is_low())
	_input.wants_sprint = true
	_input.wants_crouch = true
	_run(_settings.downed_seconds / 2.0, 6.0)
	assert_eq(_stance.kind, DOWNED, "sprint and crouch input do not lift it")
	var height: float = _stance.get_height()
	assert_between(height, _settings.downed_height + 0.1, _settings.stand_height - 0.1)
	assert_almost_eq(_stance.get_downed_amount(), 0.5, TOLERANCE, "eased, half way at half time")
	_run(_settings.downed_seconds / 2.0 + DELTA)
	assert_almost_eq(_stance.get_downed_amount(), 1.0, TOLERANCE)
	assert_almost_eq(_stance.get_height(), _settings.downed_height, TOLERANCE)
	assert_almost_eq(_stance.get_eye_height(), _settings.downed_eye_height, TOLERANCE)


func test_getting_up_goes_through_a_crouch() -> void:
	_stance.set_downed(true)
	_run(_settings.downed_seconds + DELTA)
	_stance.set_downed(false)
	assert_eq(_stance.kind, PlayerStance.Kind.CROUCH)
	_input.can_stand = false
	_run(_settings.downed_seconds + DELTA)
	assert_eq(_stance.kind, PlayerStance.Kind.CROUCH, "no room overhead: stays low")
	assert_almost_eq(_stance.get_height(), _settings.crouch_height, TOLERANCE)
	_input.can_stand = true
	_run(_settings.crouch_seconds + DELTA)
	assert_eq(_stance.kind, PlayerStance.Kind.STAND)
	assert_almost_eq(_stance.get_height(), _settings.stand_height, TOLERANCE)


func test_set_downed_false_leaves_an_upright_body_alone() -> void:
	_input.wants_sprint = true
	_run(0.1)
	_stance.set_downed(false)
	assert_eq(_stance.kind, PlayerStance.Kind.SPRINT)


func test_settled_height_for_downed_is_the_downed_height() -> void:
	assert_eq(PlayerStance.height_for(DOWNED, _settings), _settings.downed_height)
	assert_eq(PlayerStance.height_for(PlayerStance.Kind.CROUCH, _settings), _settings.crouch_height)
	assert_eq(PlayerStance.height_for(PlayerStance.Kind.STAND, _settings), _settings.stand_height)


func test_following_a_remote_downed_body_takes_as_long() -> void:
	for _step: int in roundi(_settings.downed_seconds / DELTA) + 1:
		_stance.follow(DOWNED, DELTA)
	assert_almost_eq(_stance.get_height(), _settings.downed_height, TOLERANCE)
	for _step: int in roundi(_settings.downed_seconds / DELTA) + 1:
		_stance.follow(PlayerStance.Kind.STAND, DELTA)
	assert_almost_eq(_stance.get_downed_amount(), 0.0, TOLERANCE)
	assert_almost_eq(_stance.get_height(), _settings.stand_height, TOLERANCE)


func test_force_puts_the_body_straight_down_or_up() -> void:
	_stance.force(DOWNED, 1.0)
	assert_eq(_stance.get_height(), _settings.downed_height)
	_stance.force(PlayerStance.Kind.STAND, 0.0)
	assert_eq(_stance.get_height(), _settings.stand_height)


func test_motor_crawls_and_still_accelerates() -> void:
	var motor: PlayerMotor = PlayerMotor.new(_settings)
	_input.wants_sprint = true
	var velocity: Vector3 = Vector3.ZERO
	for _step: int in 60:
		velocity = motor.step(velocity, _input, DELTA)
	assert_gt(velocity.length(), _settings.walk_speed - 0.5, "running before going down")
	motor.stance.set_downed(true)
	var last: float = velocity.length()
	velocity = motor.step(velocity, _input, DELTA)
	var braked: float = last - _settings.braking * DELTA
	assert_gt(velocity.length(), braked - TOLERANCE, "braked, not stopped")
	for _step: int in 120:
		velocity = motor.step(velocity, _input, DELTA)
	assert_almost_eq(velocity.length(), _settings.crawl_speed, TOLERANCE)
	assert_eq(motor.state.stance, DOWNED)
	assert_almost_eq(motor.state.downed_amount, 1.0, TOLERANCE)


func test_speed_scale_lowers_the_target_the_motor_accelerates_toward() -> void:
	var motor: PlayerMotor = PlayerMotor.new(_settings)
	var full: float = motor.get_target_speed(_input)
	_input.speed_scale = 0.5
	assert_almost_eq(motor.get_target_speed(_input), full * 0.5, TOLERANCE)
	var velocity: Vector3 = motor.step(Vector3.ZERO, _input, DELTA)
	assert_lt(velocity.length(), full * 0.5, "a step of acceleration, not a jump to speed")
	for _step: int in 120:
		velocity = motor.step(velocity, _input, DELTA)
	assert_almost_eq(velocity.length(), full * 0.5, TOLERANCE)


func test_a_jump_pressed_just_before_going_down_does_not_fire() -> void:
	var motor: PlayerMotor = PlayerMotor.new(_settings)
	_input.on_floor = false
	_input.jump_pressed = true
	var velocity: Vector3 = motor.step(Vector3.ZERO, _input, DELTA)
	_input.jump_pressed = false
	motor.stance.set_downed(true)
	_input.on_floor = true
	velocity = motor.step(velocity, _input, DELTA)
	assert_eq(velocity.y, 0.0, "the buffered jump is not taken by a downed body")


func test_getting_up_the_crawl_gives_way_to_the_usual_pace_as_the_body_rises() -> void:
	var motor: PlayerMotor = PlayerMotor.new(_settings)
	motor.stance.set_downed(true)
	var velocity: Vector3 = Vector3.ZERO
	for _step: int in roundi(_settings.downed_seconds / DELTA) + 1:
		velocity = motor.step(velocity, _input, DELTA)
	motor.stance.set_downed(false)
	var speeds: Array[float] = [motor.get_target_speed(_input)]
	for _step: int in roundi(_settings.downed_seconds / DELTA) + 1:
		velocity = motor.step(velocity, _input, DELTA)
		speeds.append(motor.get_target_speed(_input))
	assert_almost_eq(speeds[0], _settings.crawl_speed, TOLERANCE, "still lying: a crawl")
	var widest: float = 0.0
	for index: int in range(1, speeds.size()):
		assert_gte(speeds[index], speeds[index - 1] - TOLERANCE, "never slower as it rises")
		widest = maxf(widest, speeds[index] - speeds[index - 1])
	assert_lt(widest, (_settings.crouch_speed - _settings.crawl_speed) * 0.25, "a little a step")
