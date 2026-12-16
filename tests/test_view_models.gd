extends GutTest
## The scene-free parts of the first-person view: the spring, the stride bob
## curves and how the weapon is held.

const DELTA: float = 1.0 / 60.0
const TOLERANCE: float = 0.0001

var _data: WeaponData
var _handling: WeaponHandling


func before_each() -> void:
	_data = WeaponData.new()
	_handling = WeaponHandling.new(_data)


func _hold(wants_aim: bool, wants_lowered: bool, seconds: float) -> void:
	for _step: int in roundi(seconds / DELTA):
		_handling.update(wants_aim, wants_lowered, DELTA)


func test_spring_returns_to_rest_without_overshooting() -> void:
	var spring: DampedSpring = DampedSpring.new(12.0)
	spring.value = 1.0
	var lowest: float = 1.0
	for _step: int in 240:
		lowest = minf(lowest, spring.step(DELTA))
	assert_gte(lowest, 0.0, "never crosses zero")
	assert_almost_eq(spring.value, 0.0, 0.001)


func test_spring_moves_the_same_at_any_frame_rate() -> void:
	var coarse: DampedSpring = DampedSpring.new(12.0)
	var fine: DampedSpring = DampedSpring.new(12.0)
	coarse.push(-3.0)
	fine.push(-3.0)
	coarse.step(0.1)
	for _step: int in 100:
		fine.step(0.001)
	assert_almost_eq(coarse.value, fine.value, TOLERANCE)
	assert_almost_eq(coarse.velocity, fine.velocity, TOLERANCE)


func test_spring_push_dips_then_recovers() -> void:
	var spring: DampedSpring = DampedSpring.new(14.0)
	spring.push(-2.0)
	var deepest: float = 0.0
	for _step: int in 240:
		deepest = minf(deepest, spring.step(DELTA))
	assert_almost_eq(deepest, -2.0 / (exp(1.0) * 14.0), 0.002, "peak of a critically damped shove")
	assert_almost_eq(spring.value, 0.0, 0.001)


func test_spring_follows_a_target() -> void:
	var spring: DampedSpring = DampedSpring.new(12.0)
	for _step: int in 240:
		spring.step(DELTA, 0.5)
	assert_almost_eq(spring.value, 0.5, 0.001)


func test_bob_is_lowest_as_each_foot_lands() -> void:
	for footfall: int in 4:
		var phase: float = footfall * MovementState.PHASE_PER_STEP
		assert_almost_eq(StrideBob.vertical(phase), -1.0, TOLERANCE)
		assert_almost_eq(StrideBob.vertical(phase + PI / 2.0), 1.0, TOLERANCE, "highest mid-step")


func test_bob_leans_over_each_foot_in_turn() -> void:
	var mid_left: float = PI / 2.0
	var mid_right: float = mid_left + MovementState.PHASE_PER_STEP
	assert_almost_eq(StrideBob.lateral(mid_left), 1.0, TOLERANCE)
	assert_almost_eq(StrideBob.lateral(mid_right), -1.0, TOLERANCE)
	assert_almost_eq(StrideBob.lateral(0.0), 0.0, TOLERANCE, "centred as a foot lands")


func test_stride_takes_longer_steps_when_faster() -> void:
	var settings: PlayerMovementSettings = PlayerMovementSettings.new()
	var slow: MovementState = MovementState.new()
	var fast: MovementState = MovementState.new()
	slow.advance_stride(10.0, settings.crouch_speed, settings)
	fast.advance_stride(10.0, settings.sprint_speed, settings)
	assert_gt(slow.step_count, fast.step_count, "more steps to cover the same ground")
	assert_almost_eq(slow.stride_phase_at(0.5), slow.stride_phase / 2.0, TOLERANCE)


func test_raising_to_aim_takes_the_weapons_aim_time() -> void:
	_hold(true, false, _data.aim_seconds / 2.0)
	assert_between(_handling.get_aim_amount(), 0.2, 0.8)
	_hold(true, false, _data.aim_seconds / 2.0 + DELTA)
	assert_almost_eq(_handling.get_aim_amount(), 1.0, TOLERANCE)
	_hold(false, false, _data.aim_seconds + DELTA)
	assert_almost_eq(_handling.get_aim_amount(), 0.0, TOLERANCE)


func test_lowered_weapon_cannot_fire_until_it_is_back_up() -> void:
	assert_true(_handling.is_ready())
	_hold(false, true, DELTA)
	assert_false(_handling.is_ready(), "lowering at all blocks firing")
	_hold(false, true, 1.0)
	assert_almost_eq(_handling.get_lowered_amount(), 1.0, TOLERANCE)
	_hold(false, false, _data.ready_seconds - 2.0 * DELTA)
	assert_false(_handling.is_ready(), "still coming up")
	_hold(false, false, 3.0 * DELTA)
	assert_true(_handling.is_ready())


func test_a_lowered_weapon_drops_out_of_aim() -> void:
	_hold(true, false, 1.0)
	_hold(true, true, _data.aim_seconds + DELTA)
	assert_almost_eq(_handling.get_aim_amount(), 0.0, TOLERANCE)
