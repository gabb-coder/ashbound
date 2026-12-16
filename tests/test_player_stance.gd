extends GutTest
## Posture changes on their own: no scene, no physics body.

const DELTA: float = 1.0 / 60.0
const TOLERANCE: float = 0.001
const SPRINTING: float = 6.0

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


func test_starts_standing_at_full_height() -> void:
	assert_eq(_stance.kind, PlayerStance.Kind.STAND)
	assert_eq(_stance.get_height(), _settings.stand_height)
	assert_eq(_stance.get_eye_height(), _settings.stand_eye_height)


func test_crouching_takes_the_configured_time() -> void:
	_input.wants_crouch = true
	_run(_settings.crouch_seconds / 2.0)
	assert_eq(_stance.kind, PlayerStance.Kind.CROUCH)
	assert_between(_stance.get_height(), _settings.crouch_height + 0.1, _settings.stand_height - 0.1)
	_run(_settings.crouch_seconds / 2.0 + DELTA)
	assert_almost_eq(_stance.get_height(), _settings.crouch_height, TOLERANCE)
	assert_almost_eq(_stance.get_eye_height(), _settings.crouch_eye_height, TOLERANCE)


func test_height_and_eyes_move_together() -> void:
	_input.wants_crouch = true
	_run(_settings.crouch_seconds / 3.0)
	var height_share: float = inverse_lerp(
		_settings.stand_height, _settings.crouch_height, _stance.get_height()
	)
	var eye_share: float = inverse_lerp(
		_settings.stand_eye_height, _settings.crouch_eye_height, _stance.get_eye_height()
	)
	assert_almost_eq(height_share, eye_share, TOLERANCE)
	assert_almost_eq(height_share, _stance.get_crouch_amount(), TOLERANCE)


func test_stands_back_up_when_crouch_is_released() -> void:
	_input.wants_crouch = true
	_run(1.0)
	_input.wants_crouch = false
	_run(_settings.crouch_seconds + DELTA)
	assert_eq(_stance.kind, PlayerStance.Kind.STAND)
	assert_almost_eq(_stance.get_height(), _settings.stand_height, TOLERANCE)


func test_stays_crouched_under_a_low_ceiling() -> void:
	_input.wants_crouch = true
	_run(1.0)
	_input.wants_crouch = false
	_input.can_stand = false
	_run(1.0)
	assert_eq(_stance.kind, PlayerStance.Kind.CROUCH)
	assert_almost_eq(_stance.get_height(), _settings.crouch_height, TOLERANCE)
	_input.can_stand = true
	_run(1.0)
	assert_eq(_stance.kind, PlayerStance.Kind.STAND)


func test_sprint_needs_mostly_forward_input() -> void:
	_input.wants_sprint = true
	_run(DELTA)
	assert_eq(_stance.kind, PlayerStance.Kind.SPRINT)
	_input.wish_direction = Vector3.RIGHT
	_run(DELTA)
	assert_eq(_stance.kind, PlayerStance.Kind.STAND)


func test_cannot_sprint_until_fully_upright() -> void:
	_input.wants_crouch = true
	_run(1.0)
	_input.wants_crouch = false
	_input.wants_sprint = true
	_run(_settings.crouch_seconds / 2.0)
	assert_eq(_stance.kind, PlayerStance.Kind.STAND, "still rising")
	_run(_settings.crouch_seconds)
	assert_eq(_stance.kind, PlayerStance.Kind.SPRINT)


func _start_slide() -> void:
	_input.wants_sprint = true
	_run(DELTA, SPRINTING)
	_input.wants_crouch = true
	_run(DELTA, SPRINTING)


func test_slide_starts_from_a_fast_sprint_only() -> void:
	_start_slide()
	assert_eq(_stance.kind, PlayerStance.Kind.SLIDE)
	before_each()
	_input.wants_sprint = true
	_run(DELTA, _settings.slide_min_speed - 0.5)
	_input.wants_crouch = true
	_run(DELTA, _settings.slide_min_speed - 0.5)
	assert_eq(_stance.kind, PlayerStance.Kind.CROUCH, "too slow to slide")


func test_slide_uses_the_low_collider() -> void:
	_start_slide()
	_run(_settings.crouch_seconds, SPRINTING)
	assert_almost_eq(_stance.get_height(), _settings.crouch_height, TOLERANCE)


func test_slide_ends_when_slow_released_airborne_or_timed_out() -> void:
	_start_slide()
	_run(DELTA, _settings.slide_end_speed - 0.1)
	assert_eq(_stance.kind, PlayerStance.Kind.CROUCH, "too slow")

	before_each()
	_start_slide()
	_input.wants_crouch = false
	_run(DELTA, SPRINTING)
	assert_ne(_stance.kind, PlayerStance.Kind.SLIDE, "released")

	before_each()
	_start_slide()
	_input.on_floor = false
	_run(DELTA, SPRINTING)
	assert_eq(_stance.kind, PlayerStance.Kind.CROUCH, "left the ground")

	before_each()
	_start_slide()
	_run(_settings.slide_max_seconds + DELTA, SPRINTING)
	assert_eq(_stance.kind, PlayerStance.Kind.CROUCH, "timed out")


func test_cannot_chain_slides_inside_the_cooldown() -> void:
	_start_slide()
	_input.wants_crouch = false
	_run(_settings.crouch_seconds + DELTA, SPRINTING)
	assert_eq(_stance.kind, PlayerStance.Kind.SPRINT)
	_input.wants_crouch = true
	_run(DELTA, SPRINTING)
	assert_eq(_stance.kind, PlayerStance.Kind.CROUCH, "cooldown still running")


func test_vault_holds_until_ended() -> void:
	_stance.begin_vault()
	_input.wants_crouch = true
	_run(0.5)
	assert_eq(_stance.kind, PlayerStance.Kind.VAULT)
	_stance.end_vault()
	assert_eq(_stance.kind, PlayerStance.Kind.STAND)
