extends GutTest
## Heights worked out a few rows at a time.

const SIDE: int = 33
const ORIGIN: Vector2 = Vector2(640.0, 704.0)

var _ground: TerrainGenerator = GroundFixtures.ground()


func _job() -> HeightJob:
	return HeightJob.new(_ground, SIDE, ORIGIN, 2.0)


func test_the_heights_are_the_same_however_the_work_is_cut_up() -> void:
	var whole: HeightJob = _job()
	whole.finish()
	assert_true(whole.is_done())
	for rows: int in [1, 4, 7, SIDE + 5]:
		var job: HeightJob = _job()
		var steps: int = 1
		while not job.step(rows):
			steps += 1
		assert_eq(steps, ceili(float(SIDE) / rows), "%d rows a step" % rows)
		assert_eq(job.get_heights(), whole.get_heights())


func test_the_heights_lie_where_they_are_asked_for() -> void:
	var job: HeightJob = _job()
	job.finish()
	var heights: PackedFloat32Array = job.get_heights()
	assert_eq(heights.size(), SIDE * SIDE)
	for at: Vector2i in [Vector2i.ZERO, Vector2i(5, 0), Vector2i(0, 9), Vector2i(32, 32)]:
		var expected: float = _ground.height_at(ORIGIN.x + at.x * 2.0, ORIGIN.y + at.y * 2.0)
		assert_almost_eq(heights[at.y * SIDE + at.x], expected, 0.0001)


func test_finishing_half_way_and_going_on_afterwards_change_nothing() -> void:
	var whole: HeightJob = _job()
	whole.finish()
	var job: HeightJob = _job()
	job.step(10)
	assert_false(job.is_done())
	job.finish()
	assert_true(job.step(4), "there is no more to do")
	assert_eq(job.get_heights(), whole.get_heights())


func test_a_small_step_does_not_cost_a_copy_of_the_whole_grid() -> void:
	var big: HeightJob = HeightJob.new(_ground, 1025, ORIGIN, 1.0)
	var small: HeightJob = HeightJob.new(_ground, 1025, ORIGIN, 1.0)
	var started: int = Time.get_ticks_usec()
	big.step(8)
	var at_once: int = Time.get_ticks_usec() - started
	started = Time.get_ticks_usec()
	for _row: int in 8:
		small.step(1)
	var in_steps: int = Time.get_ticks_usec() - started
	# A copy for every value written would make either take minutes.
	assert_lt(in_steps, at_once * 3 + 10000)
	assert_lt(at_once, 2000000)
