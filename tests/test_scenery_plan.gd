extends SceneryCase
## What fills the land is the same for everybody who works it out, whatever
## they have worked out before; and each chunk keeps to itself.

## A few chunks of open land beside each other, and the pad's edge.
const SOME_LOW: Vector2i = Vector2i(1, -6)
const SOME_HIGH: Vector2i = Vector2i(7, 0)
## What stands in a chunk and what is loaded with it agree to so much, m.
const ROUNDING: float = 0.001
## What SceneryPlan.digest() tells of those chunks of each of SEEDS, and of
## which SceneryPlan.VERSION.
const VERSION_TOLD: int = 6
const DIGESTS: Array[int] = [1012358262, 3074814003, 1574344192, 721917742]


func test_the_order_things_are_asked_for_in_changes_nothing() -> void:
	for of_seed: int in [77, STORY_SEED]:
		var asked: Array[Vector2i] = coords(SOME_LOW, SOME_HIGH)
		var told: int = new_plan(of_seed).digest(asked)
		var backwards: SceneryPlan = new_plan(of_seed)
		backwards.sites_within(Vector2(300.0, -200.0), 500.0)
		var reversed: Array[Vector2i] = asked.duplicate()
		reversed.reverse()
		for coord: Vector2i in reversed:
			backwards.scatter(coord, ScatterKit.STONES)
			backwards.cell(coord)
		assert_eq(backwards.digest(asked), told, "world %d" % of_seed)


func test_other_worlds_and_other_layouts_are_told_apart() -> void:
	var asked: Array[Vector2i] = coords(SOME_LOW, SOME_HIGH)
	var told: Array[int] = []
	for of_seed: int in SEEDS:
		var one: int = plan_of(of_seed).digest(asked)
		assert_does_not_have(told, one)
		told.append(one)
	var free: SceneryPlan = SceneryPlan.new(
		TerrainGenerator.new(TERRAIN, STORY_SEED), rules, rules.free_layout
	)
	assert_does_not_have(told, free.digest(asked), "the valley's seed in free roam")


func test_work_cut_up_differently_comes_out_the_same() -> void:
	var one: SceneryPlan = new_plan(77)
	var other: SceneryPlan = new_plan(77)
	var jobs: Array[SceneryJob] = []
	var asked: Array[Vector2i] = coords(SOME_LOW, SOME_LOW + Vector2i(3, 3))
	for coord: Vector2i in asked:
		jobs.append(one.plan_cell(coord))
	# All at once, a step of each in turn.
	while not jobs.all(func(job: SceneryJob) -> bool: return job.is_done()):
		for job: SceneryJob in jobs:
			job.step()
	for index: int in asked.size():
		assert_same(jobs[index].get_cell(), one.cell(asked[index]), "kept for the next who asks")
	assert_eq(one.digest(asked), other.digest(asked))


func test_two_who_plan_one_chunk_at_once_get_the_same_cell() -> void:
	var plan: SceneryPlan = new_plan(77)
	var first: SceneryJob = plan.plan_cell(SOME_LOW)
	var second: SceneryJob = plan.plan_cell(SOME_LOW)
	first.finish()
	second.finish()
	assert_same(first.get_cell(), second.get_cell())
	assert_true(plan.has_cell(SOME_LOW))


func test_what_is_forgotten_comes_back_the_same() -> void:
	var plan: SceneryPlan = new_plan(77)
	var asked: Array[Vector2i] = coords(SOME_LOW, SOME_LOW + Vector2i(2, 2))
	var before: int = plan.digest(asked)
	# On the wall round the world, where there is nothing to work out.
	for x: int in SceneryPlan.REMEMBERED * 2 + 2:
		plan.cell(Vector2i(x, 200))
	assert_false(plan.has_cell(asked[0]), "not kept for ever")
	assert_eq(plan.digest(asked), before)


func test_everything_solid_is_whole_tagged_and_inside_its_chunk() -> void:
	for of_seed: int in SEEDS:
		var plan: SceneryPlan = plan_of(of_seed)
		var count: int = 0
		var wrong: Array[String] = []
		for coord: Vector2i in coords():
			var cell: SceneryCell = plan.cell(coord)
			var here: Rect2 = SceneryPlan.chunk_area(coord).grow(ROUNDING)
			for index: int in cell.boxes.size():
				count += 1
				var at: Vector3 = cell.boxes[index].origin
				var reach: Vector3 = _extent(cell, index)
				var area: Rect2 = Rect2(at.x - reach.x, at.z - reach.z, reach.x * 2.0, reach.z * 2.0)
				var over: float = top(cell, index) - plan.ground.ground_height(at.x, at.z)
				if not here.encloses(area):
					wrong.append("%s reaches out of %s" % [at, coord])
				if over > rules.highest:
					wrong.append("%s is %.1f m high" % [at, over])
				if cell.surfaces[index] == null:
					wrong.append("%s is of nothing" % at)
				if not cell.boxes[index].basis.is_conformal() or not is_equal_approx(
					cell.boxes[index].basis.determinant(), 1.0
				):
					wrong.append("%s is scaled" % at)
		assert_eq(wrong.slice(0, 5), [], "world %d: %d wrong" % [of_seed, wrong.size()])
		assert_gt(count, 5000, "and there is a lot of it")


func test_nothing_that_is_solid_is_low_enough_to_stumble_over() -> void:
	for of_seed: int in SEEDS:
		var plan: SceneryPlan = plan_of(of_seed)
		var low: Array[String] = []
		for coord: Vector2i in coords():
			for figure: StringName in plan.cell(coord).scatter:
				var floats: PackedFloat32Array = plan.cell(coord).scatter[figure]
				for at: int in range(0, floats.size(), ScatterKit.FLOATS_EACH):
					if ScatterStand.top_of(figure, 1) == 0.0:
						continue
					var foot: Vector3 = Vector3(floats[at + 3], floats[at + 7], floats[at + 11])
					var scale: float = Vector3(floats[at], floats[at + 4], floats[at + 8]).length()
					var over: float = (
						foot.y + ScatterKit.BODY[figure].y * scale * floats[at + 5] / scale
						- plan.ground.ground_height(foot.x, foot.z)
					)
					if over < ScatterKit.LEAST_SOLID:
						low.append("%s at %s: %.2f m" % [figure, foot, over])
		assert_eq(low.slice(0, 5), [], "world %d: %d" % [of_seed, low.size()])


func test_the_pad_and_the_edge_of_the_world_have_nothing_solid() -> void:
	var plan: SceneryPlan = plan_of(77)
	for coord: Vector2i in coords(Vector2i(-2, -3), Vector2i(2, 2)):
		assert_true(plan.cell(coord).is_empty(), "%s is on the pad" % coord)
	assert_true(plan.cell(Vector2i(125, 0)).is_empty())
	assert_gt(plan.scatter(Vector2i(0, 0), ScatterKit.STONES).size(), 0, "but stones lie about")


func test_a_world_without_rules_is_bare() -> void:
	var plan: SceneryPlan = SceneryPlan.new(TerrainGenerator.new(TERRAIN, 77), null, null)
	assert_true(plan.cell(Vector2i(9, 9)).is_empty())
	assert_eq(plan.site_of(Vector2i(3, 3)), SceneryPlan.NO_SITE)
	assert_eq(plan.sites_within(Vector2.ZERO, 900.0), [])
	assert_eq(plan.scatter(Vector2i(9, 9), ScatterKit.STONES), {})


func test_the_scatter_is_told_the_way_whoever_draws_it_wants_it() -> void:
	var plan: SceneryPlan = plan_of(77)
	var seen: Dictionary[StringName, bool] = {}
	for coord: Vector2i in coords(Vector2i(4, -12), Vector2i(9, -7)):
		for layer: StringName in ScatterKit.layers():
			var found: Dictionary[StringName, PackedFloat32Array] = plan.scatter(coord, layer)
			var again: Dictionary[StringName, PackedFloat32Array] = plan.scatter(coord, layer)
			for figure: StringName in found:
				seen[figure] = true
				assert_eq(ScatterKit.layer_of(figure), layer)
				assert_eq(found[figure].size() % ScatterKit.FLOATS_EACH, 0)
				assert_eq(found[figure].size(), again[figure].size())
				var one: PackedFloat32Array = found[figure].slice(0, ScatterKit.FLOATS_EACH)
				var basis: Basis = Basis(
					Vector3(one[0], one[4], one[8]), Vector3(one[1], one[5], one[9]),
					Vector3(one[2], one[6], one[10])
				)
				var scales: Array = range(1, ScatterKit.SIZES + 1).map(
					func(size: int) -> float: return ScatterKit.scale_of(figure, size)
				)
				assert_true(scales.any(func(scale: float) -> bool:
					return absf(scale - basis.x.length()) < ROUNDING), "one of its sizes")
				assert_gt(basis.determinant(), 0.0)
				assert_true(SceneryPlan.chunk_area(coord).has_point(Vector2(one[3], one[11])))
				assert_between(one[17], 0.0, 1.0)
	assert_eq(seen.size(), ScatterKit.figures().size(), "every figure comes somewhere")


func test_solid_and_drawn_stand_in_the_same_place() -> void:
	var cell: SceneryCell = plan_of(77).cell(Vector2i(6, -8))
	var drawn: Array[Vector2] = []
	for figure: StringName in cell.scatter:
		var floats: PackedFloat32Array = cell.scatter[figure]
		for at: int in range(0, floats.size(), ScatterKit.FLOATS_EACH):
			drawn.append(Vector2(floats[at + 3], floats[at + 11]))
	for site: ScenerySite in cell.sites:
		for piece: SceneryPiece in site.pieces():
			var at: Vector3 = site.at * piece.at.origin
			drawn.append(Vector2(at.x, at.z))
	assert_gt(cell.boxes.size(), 0)
	for index: int in cell.boxes.size():
		var foot: Transform3D = cell.boxes[index].translated_local(Vector3.DOWN * cell.halves[index].y)
		var at: Vector2 = Vector2(foot.origin.x, foot.origin.z)
		assert_true(drawn.any(func(one: Vector2) -> bool: return one.distance_to(at) < 3.0))


func test_a_clear_spot_is_near_and_clear() -> void:
	var plan: SceneryPlan = plan_of(77)
	for near: Vector3 in [Vector3(-200.0, 0.0, -60.0), Vector3(400.0, 0.0, -480.0),
			Vector3(640.0, 0.0, 640.0), Vector3(600.0, 0.0, 0.0)]:
		var spot: Vector3 = plan.clear_spot(near, 4.0)
		assert_lt(Vector2(spot.x - near.x, spot.z - near.z).length(), ScenerySpot.FURTHEST)
		assert_almost_eq(spot.y, plan.ground.ground_height(spot.x, spot.z), ROUNDING)
		for index: int in 40:
			var at: Vector2 = Vector2(spot.x, spot.z) + Vector2.from_angle(index * 0.7) * index * 0.1
			assert_true(ScenerySpot.is_clear(plan, at, 0.0), "%v" % at)
	# On top of something solid it moves.
	var cell: SceneryCell = plan.cell(Vector2i(6, -8))
	var on_it: Vector3 = cell.boxes[0].origin
	assert_false(ScenerySpot.is_clear(plan, Vector2(on_it.x, on_it.z), 0.5))
	assert_ne(plan.clear_spot(on_it, 1.0), on_it)


## Two builds whose land is filled differently must not play together. If this
## fails you have changed the land: raise SceneryPlan.VERSION, and write down
## here what the new one tells.
func test_the_version_goes_with_what_is_solid() -> void:
	var told: Array[int] = []
	for of_seed: int in SEEDS:
		told.append(plan_of(of_seed).digest(coords(SOME_LOW, SOME_HIGH)))
	assert_eq([SceneryPlan.VERSION, told], [VERSION_TOLD, DIGESTS])


## Whoever walks for hours does not carry the whole land with him, and finds
## the places he comes back to as they were.
func test_the_land_is_let_go_of_on_a_long_walk_and_comes_back_the_same() -> void:
	var plan: SceneryPlan = new_plan(77)
	var side: float = plan.rules.square_chunks * TerrainSettings.CHUNK_SIZE
	var at: Vector2 = Vector2(1400.0, -900.0)
	var before: Array[String] = _places_told(plan, at)
	assert_gt(before.size(), 3)
	var most: int = 0
	for index: int in SceneryPlan.TRACTS_REMEMBERED * 3:
		# Only named, not worked at: that is all there is to keep.
		plan.tract_of(Vector2i(200 + index % 64, index / 64))
		most = maxi(most, plan.tract_count())
	assert_eq(most, SceneryPlan.TRACTS_REMEMBERED * 2)
	var square: Vector2i = Vector2i((at / side).floor())
	assert_false(plan._tracts.has(square) or plan._older_tracts.has(square), "not kept for ever")
	assert_eq(_places_told(plan, at), before)


func _places_told(plan: SceneryPlan, at: Vector2) -> Array[String]:
	var told: Array[String] = []
	for site: ScenerySite in plan.sites_within(at, 400.0):
		told.append("%s %s %d" % [site.kind, site.at, site.from_seed])
	return told
