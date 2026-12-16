extends GutTest

const DELTA: float = 1.0 / 60.0
const TOLERANCE: float = 0.0001

var _data: WeaponData
var _recoil: WeaponRecoil
var _rng: RandomNumberGenerator


func before_each() -> void:
	_data = WeaponData.new()
	_data.recoil_pitch_degrees = 2.0
	_data.recoil_yaw_degrees = 0.0
	_data.recoil_recovery = 0.5
	_recoil = WeaponRecoil.new(_data)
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
	assert_almost_eq(first.y, -deg_to_rad(_data.recoil_snap_speed) * DELTA, TOLERANCE)
	assert_lt(absf(first.y), deg_to_rad(_data.recoil_pitch_degrees))


func test_kick_pushes_view_up_then_settles_part_way_back() -> void:
	_recoil.add_kick(_rng)
	var kick_frames: int = ceili(_data.recoil_pitch_degrees / (_data.recoil_snap_speed * DELTA))
	var after_kick: Vector2 = _total_look(kick_frames)
	# Settling begins on the frame the kick completes, so allow one frame of it.
	var one_frame_of_recovery: float = deg_to_rad(_data.recoil_recovery_speed) * DELTA
	assert_almost_eq(
		after_kick.y, -deg_to_rad(_data.recoil_pitch_degrees), one_frame_of_recovery + TOLERANCE
	)

	var settled: Vector2 = after_kick + _total_look(120)
	var expected: float = -deg_to_rad(_data.recoil_pitch_degrees) * (1.0 - _data.recoil_recovery)
	assert_almost_eq(settled.y, expected, TOLERANCE)
	assert_eq(_total_look(10), Vector2.ZERO, "nothing left to apply")


func test_no_recovery_keeps_the_full_kick() -> void:
	_data.recoil_recovery = 0.0
	_recoil.add_kick(_rng)
	assert_almost_eq(_total_look(120).y, -deg_to_rad(_data.recoil_pitch_degrees), TOLERANCE)


func test_kicks_stack() -> void:
	_data.recoil_recovery = 0.0
	_recoil.add_kick(_rng)
	_recoil.add_kick(_rng)
	assert_almost_eq(_total_look(120).y, -deg_to_rad(_data.recoil_pitch_degrees) * 2.0, TOLERANCE)


func test_sideways_kick_stays_within_limit() -> void:
	_data.recoil_yaw_degrees = 1.0
	_data.recoil_recovery = 0.0
	for _shot: int in 20:
		_recoil.add_kick(_rng)
		assert_lte(absf(_total_look(120).x), deg_to_rad(_data.recoil_yaw_degrees) + TOLERANCE)
