extends GutTest
## Rebuilding another player's movement state from what it reports.

const DELTA: float = 1.0 / 60.0
const STAND: PlayerStance.Kind = PlayerStance.Kind.STAND
const CROUCH: PlayerStance.Kind = PlayerStance.Kind.CROUCH
const SPRINT: PlayerStance.Kind = PlayerStance.Kind.SPRINT
const SLIDE: PlayerStance.Kind = PlayerStance.Kind.SLIDE
const VAULT: PlayerStance.Kind = PlayerStance.Kind.VAULT

var _settings: PlayerMovementSettings
var _remote: RemoteMovement


func before_each() -> void:
	_settings = PlayerMovementSettings.new()
	_remote = RemoteMovement.new(_settings)


func _flags(stance: PlayerStance.Kind, on_floor: bool = true) -> int:
	return PlayerStateFlags.pack(stance, on_floor, false, false)


func _run(seconds: float, velocity: Vector3, flags: int) -> void:
	for _step: int in roundi(seconds / DELTA):
		_remote.update(velocity, flags, DELTA)


func test_crouch_takes_as_long_as_on_the_owning_peer() -> void:
	var local: PlayerStance = PlayerStance.new(_settings)
	var input: MotorInput = MotorInput.new()
	input.wants_crouch = true
	for _step: int in roundi(_settings.crouch_seconds / DELTA) + 2:
		local.update(input, 0.0, DELTA)
		_remote.update(Vector3.ZERO, _flags(CROUCH), DELTA)
		assert_almost_eq(_remote.state.crouch_amount, local.get_crouch_amount(), 0.0001)
	assert_almost_eq(_remote.state.crouch_amount, 1.0, 0.0001)
	assert_almost_eq(_remote.stance.get_eye_height(), _settings.crouch_eye_height, 0.0001)


func test_state_carries_the_reported_velocity_and_stance() -> void:
	_run(0.1, Vector3(3.0, 0.0, -4.0), _flags(STAND))
	assert_eq(_remote.state.velocity, Vector3(3.0, 0.0, -4.0))
	assert_true(_remote.state.on_floor)
	assert_eq(_remote.state.stance, STAND)


func test_stride_advances_with_distance_like_the_owners() -> void:
	var owner_state: MovementState = MovementState.new()
	var speed: float = _settings.walk_speed
	for _step: int in 120:
		owner_state.advance_stride(speed * DELTA, speed, _settings)
	_run(2.0, Vector3.FORWARD * speed, _flags(STAND))
	assert_almost_eq(_remote.state.stride_phase, owner_state.stride_phase, 0.001)
	assert_eq(_remote.state.step_count, owner_state.step_count)
	assert_gt(_remote.state.step_count, 3)


func test_no_steps_while_still_in_the_air_sliding_or_climbing() -> void:
	_run(0.5, Vector3.ZERO, _flags(STAND))
	_run(0.5, Vector3.FORWARD * 4.0, _flags(STAND, false))
	_run(0.5, Vector3.FORWARD * 5.0, _flags(SLIDE))
	_run(0.5, Vector3.FORWARD * 2.0, _flags(VAULT))
	assert_eq(_remote.state.stride_phase, 0.0)


func test_how_far_it_slides_is_counted_down_the_face_from_where_the_slide_began() -> void:
	_run(0.5, Vector3.FORWARD * 5.0, _flags(STAND))
	assert_eq(_remote.state.slid, 0.0)
	_run(0.5, Vector3(3.0, -4.0, 0.0), _flags(SLIDE))
	assert_almost_eq(_remote.state.slid, 2.5, 0.01)
	_run(0.5, Vector3(3.0, -4.0, 0.0), _flags(SLIDE, false))
	assert_almost_eq(_remote.state.slid, 2.5, 0.01, "not in the air")
	_run(0.1, Vector3.ZERO, _flags(STAND))
	assert_eq(_remote.state.slid, 0.0)


func test_stride_never_needs_drawing_between_steps() -> void:
	_run(0.5, Vector3.FORWARD * 4.0, _flags(STAND))
	assert_eq(_remote.state.previous_stride_phase, _remote.state.stride_phase)


func test_landing_is_reported_once_with_the_fall_speed() -> void:
	_run(0.2, Vector3.DOWN * 5.0, _flags(STAND, false))
	assert_eq(_remote.state.landing_speed, 0.0)
	_remote.update(Vector3.ZERO, _flags(STAND), DELTA)
	assert_almost_eq(_remote.state.landing_speed, 5.0, 0.001)
	_remote.update(Vector3.ZERO, _flags(STAND), DELTA)
	assert_eq(_remote.state.landing_speed, 0.0)


func test_rising_into_a_landing_reports_no_impact() -> void:
	_run(0.2, Vector3.UP * 2.0, _flags(STAND, false))
	_remote.update(Vector3.ZERO, _flags(STAND), DELTA)
	assert_eq(_remote.state.landing_speed, 0.0)


func test_sprint_share_follows_speed() -> void:
	_run(0.1, Vector3.FORWARD * _settings.walk_speed, _flags(SPRINT))
	assert_almost_eq(_remote.state.sprint_share, 0.0, 0.001)
	_run(0.1, Vector3.FORWARD * _settings.sprint_speed, _flags(SPRINT))
	assert_almost_eq(_remote.state.sprint_share, 1.0, 0.001)


func test_weapon_is_lowered_when_running_or_climbing_only() -> void:
	_run(0.1, Vector3.FORWARD * _settings.sprint_speed, _flags(SPRINT))
	assert_true(_remote.is_weapon_lowered())
	_run(0.1, Vector3.FORWARD * _settings.walk_speed, _flags(SPRINT))
	assert_false(_remote.is_weapon_lowered(), "sprint held but not yet faster than a walk")
	_run(0.1, Vector3.FORWARD * _settings.walk_speed, _flags(STAND))
	assert_false(_remote.is_weapon_lowered())
	_run(0.1, Vector3.ZERO, _flags(VAULT))
	assert_true(_remote.is_weapon_lowered())


func test_a_downed_body_lowers_its_weapon_and_reports_how_far_down_it_is() -> void:
	_run(_settings.downed_seconds + DELTA, Vector3.ZERO, _flags(PlayerStance.Kind.DOWNED))
	assert_true(_remote.is_weapon_lowered())
	assert_almost_eq(_remote.state.downed_amount, 1.0, 0.0001)
	_run(_settings.downed_seconds + DELTA, Vector3.ZERO, _flags(STAND))
	assert_almost_eq(_remote.state.downed_amount, 0.0, 0.0001)


func test_reset_stride_starts_afresh_and_forgets_a_fall() -> void:
	_run(1.0, Vector3.FORWARD * _settings.walk_speed, _flags(STAND))
	assert_gt(_remote.state.step_count, 0)
	_run(0.2, Vector3.DOWN * 5.0, _flags(STAND, false))
	_remote.reset_stride()
	assert_eq(_remote.state.stride_phase, 0.0)
	assert_eq(_remote.state.previous_stride_phase, 0.0)
	assert_eq(_remote.state.step_count, 0)
	_remote.update(Vector3.ZERO, _flags(STAND), DELTA)
	assert_eq(_remote.state.landing_speed, 0.0, "reappearing on the ground is no landing")
