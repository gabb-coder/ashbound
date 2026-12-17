extends GutTest

const DELTA: float = 1.0 / 60.0
const TOLERANCE: float = 0.0001
const CLIMB: float = 2.0

var _pattern: RecoilPattern
var _recoil: WeaponRecoil
var _rng: RandomNumberGenerator


func before_each() -> void:
	_pattern = WeaponFixtures.straight_recoil(CLIMB)
	_pattern.recovery = 0.5
	_pattern.reset_seconds = 0.3
	_recoil = WeaponRecoil.new(_pattern)
	_rng = RandomNumberGenerator.new()
	_rng.seed = 1


func _total_look(steps: int) -> Vector2:
	var total: Vector2 = Vector2.ZERO
	for _step: int in steps:
		total += _recoil.step(DELTA)
	return total


func test_no_kick_means_no_look() -> void:
	assert_eq(_total_look(10), Vector2.ZERO)


func test_kick_is_spread_over_several_frames() -> void:
	_recoil.add_kick(_rng)
	var first: Vector2 = _recoil.step(DELTA)
	assert_almost_eq(first.y, -deg_to_rad(_pattern.kick_speed) * DELTA, TOLERANCE)
	assert_lt(absf(first.y), deg_to_rad(CLIMB))


func test_kick_pushes_view_up_then_settles_part_way_back() -> void:
	_recoil.add_kick(_rng)
	var kick_frames: int = ceili(CLIMB / (_pattern.kick_speed * DELTA))
	var after_kick: Vector2 = _total_look(kick_frames)
	# Settling begins on the frame the kick completes, so allow one frame of it.
	var one_frame_of_recovery: float = deg_to_rad(_pattern.recovery_speed) * DELTA
	assert_almost_eq(after_kick.y, -deg_to_rad(CLIMB), one_frame_of_recovery + TOLERANCE)

	var settled: Vector2 = after_kick + _total_look(120)
	assert_almost_eq(settled.y, -deg_to_rad(CLIMB) * (1.0 - _pattern.recovery), TOLERANCE)
	assert_eq(_total_look(10), Vector2.ZERO, "nothing left to apply")


func test_no_recovery_keeps_the_full_kick() -> void:
	_pattern.recovery = 0.0
	_recoil.add_kick(_rng)
	assert_almost_eq(_total_look(120).y, -deg_to_rad(CLIMB), TOLERANCE)


func test_kicks_stack() -> void:
	_pattern.recovery = 0.0
	_recoil.add_kick(_rng)
	_recoil.add_kick(_rng)
	assert_almost_eq(_total_look(120).y, -deg_to_rad(CLIMB) * 2.0, TOLERANCE)


func test_a_steadier_hold_lets_less_of_the_kick_through() -> void:
	_pattern.recovery = 0.0
	_recoil.add_kick(_rng, 0.5)
	assert_almost_eq(_total_look(120).y, -deg_to_rad(CLIMB) * 0.5, TOLERANCE)


func test_a_burst_follows_the_authored_pattern_shot_by_shot() -> void:
	_pattern.recovery = 0.0
	_pattern.climb_degrees = PackedFloat32Array([1.0, 2.0, 0.5])
	_pattern.drift_degrees = PackedFloat32Array([0.0, 0.4, -0.6])
	_pattern.reset_seconds = 10.0
	var expected: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.4, 2.0), Vector2(-0.6, 0.5)]
	for kick: Vector2 in expected:
		_recoil.add_kick(_rng)
		var look: Vector2 = _total_look(30)
		assert_almost_eq(look.x, deg_to_rad(kick.x), TOLERANCE, "drift to the right is positive")
		assert_almost_eq(look.y, -deg_to_rad(kick.y), TOLERANCE, "climb turns the view up")
	assert_eq(_recoil.get_burst_length(), 3)


func test_a_long_burst_keeps_repeating_the_end_of_the_pattern() -> void:
	_pattern.climb_degrees = PackedFloat32Array([1.0, 2.0, 3.0, 4.0])
	_pattern.drift_degrees = PackedFloat32Array([0.0, 0.1, 0.2, 0.3])
	_pattern.sustain_shots = 2
	assert_eq(_pattern.kick_of(3), Vector2(0.3, 4.0))
	assert_eq(_pattern.kick_of(4), Vector2(0.2, 3.0))
	assert_eq(_pattern.kick_of(5), Vector2(0.3, 4.0))
	assert_eq(_pattern.kick_of(6), Vector2(0.2, 3.0))
	assert_almost_eq(_pattern.weight_of(1), 0.5, TOLERANCE)
	assert_almost_eq(_pattern.weight_of(3), 1.0, TOLERANCE)


func test_a_pause_in_firing_starts_the_pattern_again() -> void:
	_pattern.climb_degrees = PackedFloat32Array([1.0, 2.0])
	_pattern.reset_seconds = 0.3
	_recoil.add_kick(_rng)
	_total_look(6)
	_recoil.add_kick(_rng)
	assert_eq(_recoil.get_burst_length(), 2, "0.1 s apart is the same burst")
	_total_look(ceili(0.3 / DELTA) + 1)
	assert_eq(_recoil.get_burst_length(), 0)


func test_chance_only_varies_the_size_of_the_authored_kick() -> void:
	_pattern.recovery = 0.0
	_pattern.variation = 0.25
	_pattern.drift_degrees = PackedFloat32Array([0.5])
	_pattern.reset_seconds = 0.0
	var sizes: Array[float] = []
	for _shot: int in 40:
		_recoil.add_kick(_rng)
		var look: Vector2 = _total_look(60)
		assert_between(-rad_to_deg(look.y), CLIMB * 0.75 - 0.001, CLIMB * 1.25 + 0.001)
		assert_almost_eq(look.x / -look.y, 0.5 / CLIMB, 0.0001, "same direction every time")
		sizes.append(-look.y)
	assert_gt(sizes.max() - sizes.min(), deg_to_rad(CLIMB) * 0.1, "but it does vary")


func test_the_model_is_told_how_heavy_the_shot_was_and_which_way_it_went() -> void:
	_pattern.climb_degrees = PackedFloat32Array([1.0, 2.0])
	_pattern.drift_degrees = PackedFloat32Array([-0.2, 0.3])
	_pattern.reset_seconds = 10.0
	_recoil.add_kick(_rng)
	assert_almost_eq(_recoil.get_last_weight(), 0.5, TOLERANCE)
	assert_eq(_recoil.get_last_side(), -1.0)
	_recoil.add_kick(_rng)
	assert_almost_eq(_recoil.get_last_weight(), 1.0, TOLERANCE)
	assert_eq(_recoil.get_last_side(), 1.0)
