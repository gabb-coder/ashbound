extends GutTest
## The houses people left: each unlike the next, each open one with two ways
## out, and nothing in them to climb on that a monster could not reach.

const MANY: int = 80
## Of the numbers a house is made of, so many different sets among MANY.
const LEAST_SETS: int = 60
const WAY_OUT: float = 2.0
## Between these heights a wall stops somebody, m.
const SHIN: float = 0.5
const HEAD: float = 1.85
const STEP: float = 0.1
## What lies loose about a house is as low as this or as high as that, m.
const LOW_TOP: float = 1.02
const HIGH_TOP: float = 2.4
const INSIDE: Array[StringName] = [
	&"stair_stub", &"dresser", &"old_table", &"bed_frame", &"floor_left", &"joists",
]
## What only a house has that somebody has just left.
const WHOLE: Array[StringName] = [&"house_shut", &"roof_ridge", &"slated", &"flagged"]
const LIVED_IN: Array[StringName] = [&"house", &"farmstead", &"hamlet"]


func _home(from_seed: int) -> HamletHouse:
	return RecipesHamlet.home(KitPlace.new(&"house", from_seed), from_seed)


func test_no_two_houses_are_alike() -> void:
	var told: Dictionary[String, int] = {}
	var sets: Dictionary[String, int] = {}
	for from_seed: int in MANY:
		var house: HamletHouse = _home(from_seed)
		var line: PackedStringArray = PackedStringArray()
		for piece: SceneryPiece in house.pieces():
			line.append("%s %s %d" % [piece.module, piece.at, piece.variety])
		told["\n".join(line)] = 1
		sets["%d %d %d %d %s %.1f %d" % [
			house.bays, house.storeys, house.state, house.hand, house.has_flags, house.rise,
			house.stone,
		]] = 1
	assert_eq(told.size(), MANY)
	assert_gt(sets.size(), LEAST_SETS, "and not in small things only")


func test_the_same_numbers_make_the_same_house() -> void:
	for from_seed: int in 12:
		var one: Array[SceneryPiece] = _home(from_seed).pieces()
		var other: Array[SceneryPiece] = _home(from_seed).pieces()
		assert_eq(one.size(), other.size())
		for index: int in one.size():
			assert_eq(one[index].module, other[index].module)
			assert_eq(one[index].at, other[index].at)


func test_an_open_house_has_two_ways_out() -> void:
	for from_seed: int in MANY:
		var house: HamletHouse = _home(from_seed)
		if house.state == HamletHouse.State.SHUT:
			continue
		assert_gte(_ways_out(house), 2, "house %d, %d bays" % [from_seed, house.bays])


## Dressed stones with nothing behind them are a shell one looks through.
func test_every_corner_has_a_wall_behind_its_dressed_stones() -> void:
	for from_seed: int in MANY:
		for ruin: HamletHouse.State in [HamletHouse.State.RUIN, HamletHouse.State.CORNER]:
			var house: HamletHouse = _home(from_seed)
			house.state = ruin
			var pieces: Array[SceneryPiece] = house.pieces()
			for piece: SceneryPiece in pieces:
				if piece.module != &"quoins":
					continue
				var foot: Vector3 = piece.at.origin
				# One piece may be of several storeys: each has its own wall.
				for storey: int in roundi(piece.size.y / HamletHouse.STOREY):
					var within: Vector3 = Vector3(
						foot.x - signf(foot.x) * HamletHouse.THICK * 0.5,
						foot.y + (storey + 0.5) * HamletHouse.STOREY,
						foot.z - signf(foot.z) * HamletHouse.THICK * 0.5
					)
					assert_true(
						_is_solid(pieces, within), "house %d at %s" % [from_seed, within]
					)


func test_nothing_in_a_house_is_a_perch() -> void:
	for module: StringName in INSIDE:
		for variety: int in KitWork.SHAPES:
			var piece: SceneryPiece = SceneryPiece.make(
				module, Transform3D.IDENTITY, Vector3.ONE, variety
			)
			var up: float = HamletHouse.STOREY - 0.12 if SceneryKit.is_raised(module) else 0.0
			for solid: ScenerySolid in SceneryKit.solids(piece):
				var top: float = _box(solid).end.y + up
				if minf(_box(solid).size.x, _box(solid).size.z) > 0.1:
					assert_true(top <= LOW_TOP or top >= HIGH_TOP, "%s ends at %.2f" % [module, top])


## Neither the stair nor the dresser, which stand at the back, are a step up
## into a window.
func test_no_window_opens_over_what_one_can_stand_on() -> void:
	for from_seed: int in MANY:
		var house: HamletHouse = _home(from_seed)
		var pieces: Array[SceneryPiece] = house.pieces()
		for step: SceneryPiece in pieces:
			if step.module != &"stair_stub" and step.module != &"dresser":
				continue
			for wall: SceneryPiece in pieces:
				if wall.module == &"bay_window":
					var away: Vector3 = wall.at.origin - step.at.origin
					assert_gt(
						Vector2(away.x, away.z).length(), 1.3, "house %d" % from_seed
					)


func test_houses_side_by_side_have_fared_differently() -> void:
	var states: int = RecipesHamlet.STATES.size()
	for index: int in states:
		var next: int = (index + RecipesHamlet.NEXT_STATE) % states
		assert_ne(RecipesHamlet.STATES[index], RecipesHamlet.STATES[next], "after %d" % index)


## A house does not come apart on a slope: it goes up or down as one.
func test_a_house_stands_on_one_level() -> void:
	var ground: TerrainGenerator = TerrainGenerator.new(SceneryCase.TERRAIN, 77)
	var pieces: Array[SceneryPiece] = SceneryRecipes.make(&"house", 3)
	var before: Array[float] = []
	for piece: SceneryPiece in pieces:
		before.append(piece.at.origin.y)
	var at: Vector2 = Vector2(420.0, -310.0)
	SceneryFooting.settle(
		pieces, Transform3D(Basis.IDENTITY, Vector3(at.x, ground.ground_height(at.x, at.y), at.y)),
		ground
	)
	var moved: float = INF
	var stood: int = 0
	for index: int in pieces.size():
		if pieces[index].building != 0:
			continue
		var by: float = pieces[index].at.origin.y - before[index]
		moved = by if moved == INF else moved
		assert_almost_eq(by, moved, 0.001, pieces[index].module)
		stood += 1
	assert_gt(stood, 10)


## Round the middle line of the four walls: how many gaps in them are wide
## enough.
func _ways_out(house: HamletHouse) -> int:
	var boxes: Array[ScenerySolid] = []
	for piece: SceneryPiece in house.pieces():
		if String(piece.module).begins_with("bay"):
			for solid: ScenerySolid in SceneryKit.solids(piece):
				var box: AABB = _box(solid)
				if box.end.y > SHIN + 0.01 and box.position.y < HEAD:
					boxes.append(solid)
	var half: Vector2 = Vector2(house.half_long() - HamletHouse.THICK * 0.5, HamletHouse.WALL)
	var ways: int = 0
	for side: Array in [
		[Vector2(-half.x, half.y), Vector2(half.x, half.y)],
		[Vector2(-half.x, -half.y), Vector2(half.x, -half.y)],
		[Vector2(-half.x, -half.y), Vector2(-half.x, half.y)],
		[Vector2(half.x, -half.y), Vector2(half.x, half.y)],
	]:
		var free: float = 0.0
		var most: float = 0.0
		var long: float = (side[0] as Vector2).distance_to(side[1])
		for index: int in floori(long / STEP) + 1:
			var at: Vector2 = (side[0] as Vector2).move_toward(side[1], index * STEP)
			free = 0.0 if _is_wall(boxes, at) else free + STEP
			most = maxf(most, free)
		ways += 1 if most >= WAY_OUT - 0.001 else 0
	return ways


func _is_wall(boxes: Array[ScenerySolid], at: Vector2) -> bool:
	return boxes.any(func(solid: ScenerySolid) -> bool:
		var there: Vector3 = solid.at.affine_inverse() * Vector3(at.x, solid.at.origin.y, at.y)
		return absf(there.x) < solid.half.x and absf(there.z) < solid.half.z)


func _box(solid: ScenerySolid) -> AABB:
	return solid.at * AABB(-solid.half, solid.half * 2.0)


static func _is_solid(pieces: Array[SceneryPiece], at: Vector3) -> bool:
	for piece: SceneryPiece in pieces:
		if piece.module == &"quoins":
			continue
		for solid: ScenerySolid in SceneryKit.solids(piece):
			if AABB(-solid.half, solid.half * 2.0).has_point(solid.at.affine_inverse() * at):
				return true
	return false


## The houses along the story road were left long ago: whoever lived there
## could still have been warned otherwise.
func test_an_old_recipe_has_no_whole_roof_and_no_shut_house() -> void:
	for kind: StringName in LIVED_IN:
		for from_seed: int in 12:
			for piece: SceneryPiece in SceneryRecipes.make(kind, from_seed, true):
				assert_false(
					piece.module in WHOLE, "%s %d has a %s" % [kind, from_seed, piece.module]
				)


func test_every_house_along_the_story_road_is_old() -> void:
	var road: SceneryArrangement = load("res://src/world/story/fields/valley_road.tres")
	var houses: int = 0
	for entry: SceneryEntry in road.entries:
		if entry.kind in LIVED_IN:
			houses += 1
			assert_true(entry.is_old, "%s at %v" % [entry.kind, entry.at])
	assert_gt(houses, 5)
