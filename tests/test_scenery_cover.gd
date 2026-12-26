extends SceneryCase
## What covers the ground: grass that stands in swathes and not evenly, none of
## it where people walk, woods large enough to lose one's way in and open
## enough to walk through, and a wind that is the same in the grass as in the
## air.

const WORLD: int = 77
const GUSTS: GustSettings = preload("res://src/world/scenery/air/default_gusts.tres")
## Plants are counted in squares of this side, m, over so many chunks a side.
const SQUARE: float = 8.0
const LOOK_LOW: Vector2i = Vector2i(5, 5)
const LOOK_HIGH: Vector2i = Vector2i(13, 13)
## A square with so many swathes of grass is thick with it, and with at most so
## many it is as good as bare.
const THICK: int = 8
const THIN: int = 2
## Shares of the land that are to be thick and thin at the least.
const LEAST_THICK: float = 0.12
const LEAST_THIN: float = 0.25
## How wide stretches of thick grass are on the average, m.
const NARROWEST: float = 10.0
const WIDEST: float = 60.0
## A wood is a run of squares this wide, m, with at least so many trees in
## each (25 on a hectare and more); there is one of so many hectares within
## WOOD_WITHIN m of the yard in every world.
const WOOD_SQUARE: float = 32.0
const WOOD_TREES: int = 5
const WOOD_HECTARES: float = 8.0
const WOOD_WITHIN: int = 14
## Room to walk between any two solid things of a wood, m.
const GAP: float = 1.5
## Patches on the shelf round the farm at the least: one on some 20 m².
const FARM_LEAST: int = 400
const FARM_EDGE_LEAST: int = 120


func test_grass_stands_in_swathes_with_open_ground_between() -> void:
	var many: Dictionary[Vector2i, int] = _count([&"swathe"], SQUARE)
	var side: int = (LOOK_HIGH.x - LOOK_LOW.x) * roundi(CHUNK / SQUARE)
	var corner: Vector2i = LOOK_LOW * roundi(CHUNK / SQUARE)
	var thick: int = 0
	var thin: int = 0
	var runs: int = 0
	for x: int in side:
		var was_thick: bool = false
		for z: int in side:
			var here: int = many.get(corner + Vector2i(x, z), 0)
			thick += 1 if here >= THICK else 0
			thin += 1 if here <= THIN else 0
			runs += 1 if here >= THICK and not was_thick else 0
			was_thick = here >= THICK
	assert_gt(thick / float(side * side), LEAST_THICK, "thick with grass")
	assert_gt(thin / float(side * side), LEAST_THIN, "open")
	assert_between(thick * SQUARE / maxi(runs, 1), NARROWEST, WIDEST, "m across a swathe")


func test_no_plant_hangs_into_a_worn_way() -> void:
	for of_seed: int in [WORLD, STORY_SEED] as Array[int]:
		var plan: SceneryPlan = plan_of(of_seed)
		for coord: Vector2i in coords(Vector2i(-6, -8), Vector2i(4, -2)):
			var found: Dictionary[StringName, PackedFloat32Array] = plan.scatter(coord, ScatterKit.COVER)
			for figure: StringName in found:
				for at: Vector2 in _feet(found[figure]):
					if plan.clearing.is_on_way(at, rules.way_half):
						fail_test("%s at %v, world %d" % [figure, at, of_seed])
						return
	pass_test("none does")


## Where nothing higher than SceneryClearing.FLAT_ON_WAY is allowed the ground
## is not bare either: there the grass is short.
func test_short_grass_may_lie_where_people_walk() -> void:
	var highest: float = ScatterKit.BODY[&"trodden"].y * ScatterKit.scale_of(&"trodden", ScatterKit.SIZES)
	assert_lte(highest, SceneryClearing.FLAT_ON_WAY)


func test_the_hill_comes_down_to_the_farm() -> void:
	var farm: SiteStamp = SITES.get_stamp(&"farm")
	var plan: SceneryPlan = plan_of(STORY_SEED)
	var bare: float = farm.inner_radius - plan.layout.grown_in[&"farm"]
	var on_shelf: int = 0
	var on_level: int = 0
	var middle: Vector2i = TerrainSettings.chunk_at(farm.centre.x, farm.centre.y)
	for coord: Vector2i in coords(middle - Vector2i.ONE * 2, middle + Vector2i.ONE * 2):
		var found: Dictionary[StringName, PackedFloat32Array] = plan.scatter(coord, ScatterKit.COVER)
		for figure: StringName in found:
			for at: Vector2 in _feet(found[figure]):
				var away: float = at.distance_to(farm.centre)
				assert_gt(away, bare, "none in the middle of the yard")
				on_level += 1 if away < farm.inner_radius else 0
				on_shelf += 1 if away < farm.outer_radius() else 0
	assert_gt(on_shelf, FARM_LEAST)
	assert_gt(on_level, FARM_EDGE_LEAST, "and over the edge of its level ground")


func test_grass_is_laid_over_the_way_the_wind_has_gone() -> void:
	var plan: SceneryPlan = plan_of(WORLD)
	var floats: PackedFloat32Array = plan.scatter(LOOK_LOW, ScatterKit.COVER).get(
		&"swathe", PackedFloat32Array())
	assert_gt(floats.size(), 0)
	for at: int in range(0, floats.size(), ScatterKit.FLOATS_EACH):
		var toward: Vector2 = Vector2(floats[at], floats[at + 8]).normalized()
		assert_gt(toward.dot(plan.wind), 0.8)


func test_every_world_has_a_wood_to_get_lost_in() -> void:
	for of_seed: int in SEEDS:
		var trees: Dictionary[Vector2i, int] = {}
		var plan: SceneryPlan = plan_of(of_seed)
		for coord: Vector2i in coords(
			Vector2i(-WOOD_WITHIN, -WOOD_WITHIN), Vector2i(WOOD_WITHIN, WOOD_WITHIN)
		):
			var cell: SceneryCell = plan.cell(coord)
			for figure: StringName in cell.scatter:
				if ScatterKit.layer_of(figure) == ScatterKit.TREES:
					for at: Vector2 in _feet(cell.scatter[figure]):
						var square: Vector2i = Vector2i((at / WOOD_SQUARE).floor())
						trees[square] = trees.get(square, 0) + 1
		var largest: int = _largest_run(trees)
		assert_gt(
			largest * WOOD_SQUARE * WOOD_SQUARE / 10000.0, WOOD_HECTARES, "hectares, world %d" % of_seed)


func test_one_can_walk_between_the_trees() -> void:
	for rule: SceneryScatterRule in rules.scatter:
		if ScatterKit.layer_of(rule.figures[0]) == ScatterKit.TREES:
			assert_gte(rule.apart, GAP, "between %s and whatever is there" % rule.figures[0])


func test_the_grass_feels_the_wind_there_is() -> void:
	var eye: Vector2 = Vector2(430.0, -280.0)
	var way: Vector2 = GUSTS.toward.normalized()
	for now: float in [3.0, 47.5, 900.25] as Array[float]:
		var there: PackedFloat32Array = BentPlants.along_wind(eye, now, GUSTS)
		assert_eq(there.size(), BentPlants.STATIONS)
		for station: int in there.size():
			var off: float = (station - 3.5) * BentPlants.SPACING
			assert_almost_eq(
				there[station], Gusts.strength_at(now, eye + way * off, GUSTS), 0.0001)
	var shader: String = FileAccess.get_file_as_string("res://src/world/scenery/scenery_plants.gdshader")
	assert_string_contains(shader, "GUST_SPACING = %.1f;" % BentPlants.SPACING)


func _count(figures: Array[StringName], side: float) -> Dictionary[Vector2i, int]:
	var many: Dictionary[Vector2i, int] = {}
	for coord: Vector2i in coords(LOOK_LOW, LOOK_HIGH):
		var found: Dictionary[StringName, PackedFloat32Array] = plan_of(WORLD).scatter(
			coord, ScatterKit.layer_of(figures[0]))
		for figure: StringName in figures:
			for at: Vector2 in _feet(found.get(figure, PackedFloat32Array())):
				var square: Vector2i = Vector2i((at / side).floor())
				many[square] = many.get(square, 0) + 1
	return many


static func _feet(floats: PackedFloat32Array) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()
	for at: int in range(0, floats.size(), ScatterKit.FLOATS_EACH):
		found.append(Vector2(floats[at + 3], floats[at + 11]))
	return found


## How many squares with enough trees hang together at the most.
static func _largest_run(trees: Dictionary[Vector2i, int]) -> int:
	var left: Dictionary[Vector2i, bool] = {}
	for square: Vector2i in trees:
		if trees[square] >= WOOD_TREES:
			left[square] = true
	var largest: int = 0
	while not left.is_empty():
		var open: Array[Vector2i] = [left.keys()[0]]
		left.erase(open[0])
		var many: int = 0
		while not open.is_empty():
			var here: Vector2i = open.pop_back()
			many += 1
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN] as Array[Vector2i]:
				if left.erase(here + step):
					open.append(here + step)
		largest = maxi(largest, many)
	return largest
