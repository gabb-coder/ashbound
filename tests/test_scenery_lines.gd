extends SceneryCase
## The old boundaries, walls and burnt hedges: how long they are, that they
## lie end to end and that nobody has to walk far to get through; and the worn
## ways, on which nothing stands and whose stones lie along both sides.

const WORLD: int = 77
## Two segments with less between them than this are one closed line, m.
const JOINED: float = 0.05
## A way through is at least so wide and comes this often, m.
const WIDE_ENOUGH: float = 3.0
const OFTEN_ENOUGH: float = 25.0
## Nothing solid reaches nearer to the middle line of a worn way than this, m.
const SOLID_OFF: float = 1.0
## Stones are counted in strips so wide, m: in the middle of the way and where
## the wheels have thrown them.
const STRIP: float = 0.5
const VERGE: float = 2.0


func _lines() -> Array[SceneryFieldWall]:
	var found: Array[SceneryFieldWall] = []
	var seen: Dictionary[Vector2i, bool] = {}
	var plan: SceneryPlan = plan_of(WORLD)
	for coord: Vector2i in coords():
		# A boundary is laid when a chunk near it is planned.
		plan.cell(coord)
		var square: Vector2i = plan.square_at(coord)
		if not seen.has(square):
			seen[square] = true
			found.append_array(plan.tract_of(square).walls)
	return found


## The parts nobody gets through, each as x, how far along the line it begins,
## and y, where it ends, m.
func _closed_parts(line: SceneryFieldWall) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()
	var along: float = 0.0
	for index: int in line.figures.size():
		var from: Vector3 = line.ends[index * 2]
		if index > 0:
			along += line.ends[index * 2 - 1].distance_to(from)
		var length: float = from.distance_to(line.ends[index * 2 + 1])
		if SceneryFieldWall.CLOSED.has(line.figures[index]):
			var last: int = found.size() - 1
			if last >= 0 and along - found[last].y < JOINED:
				found[last].y = along + length
			else:
				found.append(Vector2(along, along + length))
		along += length
	return found


func test_there_are_long_walls_and_hedges() -> void:
	var hedges: int = 0
	var walls: int = 0
	var long: int = 0
	for line: SceneryFieldWall in _lines():
		if line.figures.is_empty():
			continue
		var length: float = line.ends[0].distance_to(line.ends[-1])
		assert_lte(length, rules.wall_longest + 1.0)
		long += 1 if length >= rules.wall_shortest * 0.8 else 0
		hedges += 1 if line.is_hedge else 0
		walls += 0 if line.is_hedge else 1
	gut.p("%d walls, %d hedges, %d of them long" % [walls, hedges, long])
	assert_gt(hedges, 5)
	assert_gt(walls, 15)
	assert_gt(long, (hedges + walls) / 2)


func test_a_way_through_is_never_far() -> void:
	for line: SceneryFieldWall in _lines():
		var closed: PackedVector2Array = _closed_parts(line)
		var since: float = 0.0
		for index: int in closed.size():
			# What is too narrow to be a way through counts as closed.
			if index == 0 or closed[index].x - closed[index - 1].y >= WIDE_ENOUGH:
				since = closed[index].x
			if closed[index].y - since > OFTEN_ENOUGH:
				fail_test("%.0f m of %s without a way through" % [
					closed[index].y - since, "hedge" if line.is_hedge else "wall",
				])
				return
	pass_test("ways through everywhere")


func test_nothing_solid_stands_on_a_worn_way() -> void:
	for of_seed: int in SEEDS:
		var plan: SceneryPlan = plan_of(of_seed)
		var found: Array[String] = []
		for coord: Vector2i in coords():
			var worn: WornGround = plan.worn.touching(SceneryPlan.chunk_area(coord).grow(SOLID_OFF))
			var cell: SceneryCell = plan.cell(coord)
			for index: int in cell.boxes.size():
				for corner: int in 8:
					var at: Vector3 = cell.boxes[index] * (cell.halves[index] * Vector3(
						1 if corner & 1 else -1, 1 if corner & 2 else -1, 1 if corner & 4 else -1
					))
					if worn.distance_to(at.x, at.z) < SOLID_OFF:
						found.append("%v" % at)
		assert_eq(found.slice(0, 3), [], "world %d" % of_seed)


func test_stones_line_the_ways_and_hardly_any_lies_on_them() -> void:
	var plan: SceneryPlan = plan_of(WORLD)
	var on_way: int = 0
	var beside: int = 0
	for coord: Vector2i in coords(Vector2i(-6, -8), Vector2i(6, 6)):
		var worn: WornGround = plan.worn.touching(SceneryPlan.chunk_area(coord))
		if plan.is_bare(coord):
			continue
		var stones: Dictionary[StringName, PackedFloat32Array] = plan.scatter(coord, ScatterKit.STONES)
		for figure: StringName in stones:
			for first: int in range(0, stones[figure].size(), ScatterKit.FLOATS_EACH):
				var away: float = worn.distance_to(stones[figure][first + 3], stones[figure][first + 11])
				on_way += 1 if away < STRIP else 0
				beside += 1 if away >= VERGE and away < VERGE + STRIP else 0
	gut.p("%d stones on the ways, %d along them" % [on_way, beside])
	assert_gt(beside, 100)
	assert_lt(on_way, beside / 10)
