extends GutTest
## The barn's loose sheet: the same bangs for everyone however they are asked
## for, in gusts and lulls as planned.

const SETTINGS: RoofBangSettings = preload("res://src/world/story/roof_bang_settings.tres")
const BEGAN: float = 137.25


func _all(is_storm: bool, seconds: float = 200.0) -> Array[Vector2]:
	return RoofBang.between(BEGAN - 5.0, BEGAN + seconds, BEGAN, is_storm, SETTINGS)


func test_it_is_the_same_in_whatever_pieces_it_is_asked_for() -> void:
	for is_storm: bool in [false, true]:
		var whole: Array[Vector2] = _all(is_storm)
		assert_gt(whole.size(), 2)
		for step: float in [0.007, 0.31, 7.0]:
			var pieces: Array[Vector2] = []
			var at: float = BEGAN - 5.0
			while at < BEGAN + 200.0:
				var to: float = minf(at + step, BEGAN + 200.0)
				pieces.append_array(RoofBang.between(at, to, BEGAN, is_storm, SETTINGS))
				at = to
			assert_eq(pieces, whole, "in steps of %.3f s" % step)
	var late: Array[Vector2] = RoofBang.between(BEGAN + 60.0, BEGAN + 200.0, BEGAN, true, SETTINGS)
	assert_eq(late, _all(true).slice(-late.size()), "for one who joins later")


func test_while_the_crew_looks_on_it_bangs_at_once_and_every_90_s() -> void:
	var bangs: Array[Vector2] = _all(false, 200.0)
	assert_eq(bangs.size(), 3)
	for number: int in 3:
		assert_almost_eq(bangs[number].x, BEGAN + 90.0 * number, 0.001)


func test_in_the_wind_gusts_of_three_to_six_and_lulls_that_grow() -> void:
	var bangs: Array[Vector2] = _all(true, 400.0)
	assert_eq(bangs[0].x, BEGAN, "at once")
	var in_gust: int = 1
	var lulls: Array[float] = []
	for index: int in range(1, bangs.size()):
		var gap: float = bangs[index].x - bangs[index - 1].x
		assert_between(bangs[index].y, SETTINGS.least_strength, 1.0)
		if gap < 2.0:
			assert_between(gap, 0.7, 1.6)
			in_gust += 1
			continue
		assert_between(in_gust, 3, 6)
		in_gust = 1
		lulls.append(gap)
	assert_between(lulls[0], 5.0, 5.6)
	for index: int in range(1, lulls.size()):
		assert_gt(lulls[index], lulls[index - 1] - 0.001)
	assert_almost_eq(lulls[-1], 11.0, 0.001)


func test_nothing_before_it_began_nor_without_a_moment() -> void:
	assert_eq(RoofBang.between(0.0, BEGAN - 0.1, BEGAN, true, SETTINGS).size(), 0)
	assert_eq(RoofBang.between(0.0, 500.0, INF, true, SETTINGS).size(), 0)
	assert_eq(RoofBang.between(500.0, 400.0, BEGAN, false, SETTINGS).size(), 0)


func test_the_sheet_is_up_before_a_bang_and_down_on_it() -> void:
	var before: float = LooseSheet.angle_at(
		BEGAN + SETTINGS.calm_every - SETTINGS.slam_seconds, BEGAN, false, SETTINGS
	)
	assert_almost_eq(rad_to_deg(before), SETTINGS.lift_degrees * SETTINGS.calm_strength, 0.5)
	assert_almost_eq(LooseSheet.angle_at(BEGAN + SETTINGS.calm_every, BEGAN, false, SETTINGS), 0.0, 0.01)
	assert_eq(LooseSheet.angle_at(BEGAN + 20.0, BEGAN, false, SETTINGS), 0.0)
	assert_eq(LooseSheet.angle_at(BEGAN + 20.0, INF, false, SETTINGS), 0.0)
