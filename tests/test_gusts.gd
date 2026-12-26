extends GutTest
## The wind over the open land (Gusts): the same for every peer, never still
## for good, and its sum is really its sum.

const GUSTS: GustSettings = preload("res://src/world/scenery/air/default_gusts.tres")
const YARD: Vector2 = Vector2(40.0, -60.0)


func test_a_gust_is_the_same_whoever_asks_and_whenever() -> void:
	var first: PackedFloat32Array = []
	for second: int in 200:
		first.append(Gusts.strength_at(second * 1.7, YARD, GUSTS))
	# A peer who joined late has asked about nothing yet, and asks backwards.
	Gusts._sums.clear()
	for second: int in range(199, -1, -1):
		assert_eq(first[second], PackedFloat32Array([Gusts.strength_at(second * 1.7, YARD, GUSTS)])[0])
	var other: GustSettings = GUSTS.duplicate()
	assert_eq(Gusts.run_at(900.0, YARD, GUSTS), Gusts.run_at(900.0, YARD, other))


func test_it_stays_between_its_lull_and_one_and_reaches_both() -> void:
	var low: float = 1.0
	var high: float = 0.0
	for step: int in 6000:
		var strength: float = Gusts.strength_at(step * 0.1, YARD, GUSTS)
		low = minf(low, strength)
		high = maxf(high, strength)
	assert_almost_eq(low, GUSTS.lull, 0.001)
	assert_between(high, 0.8, 1.0)


func test_it_never_jumps() -> void:
	var last: float = Gusts.strength_at(0.0, YARD, GUSTS)
	var most: float = 0.0
	for step: int in range(1, 20000):
		var strength: float = Gusts.strength_at(step / 60.0, YARD, GUSTS)
		most = maxf(most, absf(strength - last))
		last = strength
	assert_lt(most, 0.02, "in one frame at 60 Hz")


func test_a_gust_goes_by_with_the_wind() -> void:
	var way: Vector2 = GUSTS.toward.normalized()
	var later: float = 55.0 / GUSTS.front_speed
	for second: int in range(0, 100, 3):
		assert_almost_eq(
			Gusts.strength_at(second, YARD, GUSTS),
			Gusts.strength_at(second + later, YARD + way * 55.0, GUSTS), 0.001
		)


func test_all_of_a_gust_fits_into_its_stretch() -> void:
	assert_lte(GUSTS.comes_in + GUSTS.most_blow + GUSTS.goes_in, GUSTS.every)


func test_the_run_is_the_sum_of_the_strength() -> void:
	for place: Vector2 in [YARD, Vector2(-3000.0, 900.0), Vector2(7000.0, 0.0)]:
		var sum: float = 0.0
		var step: float = 0.02
		for index: int in 4000:
			sum += Gusts.strength_at(30.0 + (index + 0.5) * step, place, GUSTS) * step
		var run: float = Gusts.run_at(110.0, place, GUSTS) - Gusts.run_at(30.0, place, GUSTS)
		assert_almost_eq(run, sum, 0.01, "at %s" % place)
		assert_almost_eq(Gusts.mean_over(110.0, 80.0, place, GUSTS), sum / 80.0, 0.001)


func test_asking_costs_next_to_nothing_late_in_a_session() -> void:
	Gusts.run_at(7200.0, YARD, GUSTS)
	var began: int = Time.get_ticks_usec()
	for index: int in 1000:
		Gusts.run_at(7200.0 + index * 0.016, YARD, GUSTS)
	assert_lt((Time.get_ticks_usec() - began) / 1000.0, 60.0, "us for one")
