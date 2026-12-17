extends GutTest

const FRAME: float = 1.0 / 120.0

var _shake: CameraShake


func before_each() -> void:
	_shake = CameraShake.new(16.0, 4.0)


func test_is_still_until_jolted() -> void:
	assert_eq(_shake.step(FRAME), Vector3.ZERO)
	assert_eq(_shake.get_amount(), 0.0)


func test_a_jolt_rattles_every_axis() -> void:
	_shake.add(1.0)
	var furthest: Vector3 = Vector3.ZERO
	for _step: int in 30:
		furthest = furthest.max(_shake.step(FRAME).abs())
	assert_gt(furthest.x, 0.3)
	assert_gt(furthest.y, 0.3)
	assert_gt(furthest.z, 0.3)


func test_never_throws_further_than_a_full_shake() -> void:
	_shake.add(5.0)
	assert_eq(_shake.get_amount(), 1.0, "jolts add up to one full shake at most")
	for _step: int in 60:
		var thrown: Vector3 = _shake.step(FRAME).abs()
		assert_true(thrown.x <= 1.0 and thrown.y <= 1.0 and thrown.z <= 1.0)


func test_drains_away_at_its_decay_rate_then_is_still() -> void:
	_shake.add(1.0)
	for _step: int in 15:
		_shake.step(FRAME)
	assert_almost_eq(_shake.get_amount(), 1.0 - 4.0 * 15.0 * FRAME, 0.0001)
	for _step: int in 30:
		_shake.step(FRAME)
	assert_eq(_shake.get_amount(), 0.0)
	assert_eq(_shake.step(FRAME), Vector3.ZERO)


func test_small_jolts_barely_show_next_to_big_ones() -> void:
	var small: CameraShake = CameraShake.new(16.0, 0.0)
	var big: CameraShake = CameraShake.new(16.0, 0.0)
	small.add(0.25)
	big.add(1.0)
	var ratio: float = small.step(FRAME).length() / big.step(FRAME).length()
	assert_almost_eq(ratio, 0.25 * 0.25, 0.0001, "size goes with the square of the amount")


func test_jolts_add_up() -> void:
	_shake.add(0.2)
	_shake.add(0.3)
	assert_almost_eq(_shake.get_amount(), 0.5, 0.0001)
	_shake.add(-1.0)
	assert_almost_eq(_shake.get_amount(), 0.5, 0.0001, "a negative jolt is ignored")


func test_same_rattle_at_any_frame_rate() -> void:
	var coarse: CameraShake = CameraShake.new(16.0, 4.0)
	coarse.add(1.0)
	_shake.add(1.0)
	var fine_thrown: Vector3 = Vector3.ZERO
	for _step: int in 12:
		fine_thrown = _shake.step(0.1 / 12.0)
	var coarse_thrown: Vector3 = Vector3.ZERO
	for _step: int in 3:
		coarse_thrown = coarse.step(0.1 / 3.0)
	assert_almost_eq(fine_thrown, coarse_thrown, Vector3.ONE * 0.0001)


func test_starts_from_the_same_place_each_time() -> void:
	_shake.add(0.5)
	var first: Vector3 = _shake.step(FRAME)
	for _step: int in 60:
		_shake.step(FRAME)
	_shake.add(0.5)
	assert_almost_eq(_shake.step(FRAME), first, Vector3.ONE * 0.0001)
