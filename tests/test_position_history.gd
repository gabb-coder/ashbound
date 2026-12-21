extends GutTest

const SETTINGS: LagCompensationSettings = preload("res://src/net/default_lag_compensation.tres")
const TICKS_PER_SECOND: int = 60
const TICK: float = 1.0 / TICKS_PER_SECOND
const CAPACITY: int = 71
const EPSILON: float = 0.00001

var _points: PackedVector3Array = PackedVector3Array()
var _radii: PackedFloat32Array = PackedFloat32Array()


## Two channels: the first at `x` on the x axis, the second a metre above it.
func _record(history: PositionHistory, stamp: float, x: float, radius: float = 0.5) -> bool:
	return history.record(
		stamp,
		PackedVector3Array([Vector3(x, 0.0, 0.0), Vector3(x, 1.0, 0.0)]),
		PackedFloat32Array([radius, radius * 0.5]),
	)


func test_capacity_covers_the_rewind_window_at_sixty_hertz() -> void:
	assert_eq(SETTINGS.history_capacity(TICKS_PER_SECOND), CAPACITY)


func test_record_rejects_equal_and_older_stamps() -> void:
	var history: PositionHistory = PositionHistory.new(2, CAPACITY)
	assert_true(_record(history, 10.0, 1.0))
	assert_false(_record(history, 10.0, 2.0), "the same stamp again")
	assert_false(_record(history, 9.5, 3.0), "an older stamp")
	assert_eq(history.size(), 1)
	history.sample(10.0, _points, _radii)
	assert_eq(_points[0], Vector3(1.0, 0.0, 0.0), "the first pose was kept")
	assert_true(_record(history, 10.001, 4.0), "a newer stamp, even barely")


func test_record_rejects_the_wrong_number_of_channels() -> void:
	var history: PositionHistory = PositionHistory.new(2, CAPACITY)
	var one: PackedVector3Array = PackedVector3Array([Vector3.ZERO])
	assert_false(history.record(1.0, one, PackedFloat32Array([0.5])))
	assert_false(history.record(NAN, one, PackedFloat32Array([0.5])))
	assert_true(history.is_empty())


func test_an_empty_history_leaves_the_outputs_untouched() -> void:
	var history: PositionHistory = PositionHistory.new(2, CAPACITY)
	var points: PackedVector3Array = PackedVector3Array([Vector3.ONE])
	var radii: PackedFloat32Array = PackedFloat32Array([7.0])
	assert_eq(history.sample(1.0, points, radii), PositionHistory.Coverage.EMPTY)
	assert_eq(points, PackedVector3Array([Vector3.ONE]))
	assert_eq(radii, PackedFloat32Array([7.0]))
	assert_true(is_nan(history.newest_time()))


func test_a_time_between_two_stamps_is_interpolated() -> void:
	var history: PositionHistory = PositionHistory.new(2, CAPACITY)
	_record(history, 1.0, 0.0)
	_record(history, 1.0 + TICK, 2.0)
	assert_eq(history.sample(1.0 + TICK * 0.5, _points, _radii), PositionHistory.Coverage.INSIDE)
	assert_almost_eq(_points[0], Vector3(1.0, 0.0, 0.0), Vector3.ONE * EPSILON)
	assert_almost_eq(_points[1], Vector3(1.0, 1.0, 0.0), Vector3.ONE * EPSILON)
	assert_eq(history.sample(1.0 + TICK * 0.25, _points, _radii), PositionHistory.Coverage.INSIDE)
	assert_almost_eq(_points[0].x, 0.5, EPSILON)


func test_a_time_on_a_stamp_gives_that_pose() -> void:
	var history: PositionHistory = PositionHistory.new(2, CAPACITY)
	_record(history, 1.0, 0.0)
	_record(history, 2.0, 5.0)
	assert_eq(history.sample(2.0, _points, _radii), PositionHistory.Coverage.INSIDE)
	assert_eq(_points[0].x, 5.0)
	assert_eq(history.sample(1.0, _points, _radii), PositionHistory.Coverage.INSIDE)
	assert_eq(_points[0].x, 0.0)


func test_times_outside_the_ring_are_clamped_and_reported() -> void:
	var history: PositionHistory = PositionHistory.new(2, CAPACITY)
	_record(history, 1.0, -3.0)
	_record(history, 2.0, 3.0)
	assert_eq(history.sample(0.5, _points, _radii), PositionHistory.Coverage.BEFORE_OLDEST)
	assert_eq(_points[0].x, -3.0, "the oldest pose")
	assert_eq(history.sample(2.5, _points, _radii), PositionHistory.Coverage.AFTER_NEWEST)
	assert_eq(_points[0].x, 3.0, "the newest pose")


func test_the_radius_between_stamps_is_the_larger_of_the_two() -> void:
	var history: PositionHistory = PositionHistory.new(2, CAPACITY)
	_record(history, 1.0, 0.0, 0.2)
	_record(history, 2.0, 0.0, 0.6)
	history.sample(1.1, _points, _radii)
	assert_almost_eq(_radii[0], 0.6, EPSILON, "a growing radius is taken at its largest")
	assert_almost_eq(_radii[1], 0.3, EPSILON)
	_record(history, 3.0, 0.0, 0.1)
	history.sample(2.9, _points, _radii)
	assert_almost_eq(_radii[0], 0.6, EPSILON, "and so is a shrinking one")


func test_the_ring_keeps_only_the_newest_entries_once_full() -> void:
	var history: PositionHistory = PositionHistory.new(2, CAPACITY)
	var recorded: int = CAPACITY + 29
	for index: int in recorded:
		assert_true(_record(history, index * TICK, float(index)))
	assert_eq(history.size(), CAPACITY)
	var oldest: int = recorded - CAPACITY
	assert_almost_eq(history.oldest_time(), oldest * TICK, EPSILON)
	assert_almost_eq(history.newest_time(), (recorded - 1) * TICK, EPSILON)
	assert_eq(history.sample(0.0, _points, _radii), PositionHistory.Coverage.BEFORE_OLDEST)
	assert_eq(_points[0].x, float(oldest), "the overwritten entries are gone")
	# Every pair of neighbours, including the pair across the wrap, still lerps.
	for index: int in range(oldest, recorded - 1):
		history.sample((index + 0.5) * TICK, _points, _radii)
		assert_almost_eq(_points[0].x, index + 0.5, 0.0001, "between %d and %d" % [index, index + 1])


func test_stamps_keep_millisecond_precision_late_in_a_session() -> void:
	var history: PositionHistory = PositionHistory.new(2, CAPACITY)
	var late: float = 100000.5
	assert_true(_record(history, late, 0.0))
	assert_true(_record(history, late + 0.001, 1.0), "a millisecond later is newer")
	assert_eq(history.sample(late + 0.0005, _points, _radii), PositionHistory.Coverage.INSIDE)
	assert_almost_eq(_points[0].x, 0.5, 0.001)
	assert_eq(history.newest_time(), late + 0.001)


func test_clear_empties_the_ring() -> void:
	var history: PositionHistory = PositionHistory.new(2, CAPACITY)
	_record(history, 1.0, 0.0)
	_record(history, 2.0, 1.0)
	history.clear()
	assert_true(history.is_empty())
	assert_eq(history.size(), 0)
	assert_eq(history.sample(1.5, _points, _radii), PositionHistory.Coverage.EMPTY)
	assert_true(_record(history, 0.5, 0.0), "any stamp is newer than nothing")
