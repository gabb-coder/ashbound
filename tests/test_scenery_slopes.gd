extends SceneryCase
## What stands or lies on open ground meets it, however that slopes: no rim of
## it hangs in the air, and nothing has gone so deep that it is gone. Rocks of
## one crag or tor leave no cleft that somebody can fall into and not get out
## of; and nothing but what belongs there stands on a point.

const WORLDS: Array[int] = [1, 5, 77, 4242, 9001, 4871]
const LOWEST: Vector2i = Vector2i(-9, -9)
const HIGHEST: Vector2i = Vector2i(9, 9)
## So much of a rim may be further than this from the ground, m.
const RIM_SHARE: float = 0.1
const CLEAR: float = 0.1
## What is drawn this far over the lowest of a foot is its rim too, m: and of
## what is solid, whose foot goes down into the ground anyhow.
const RIM: float = 0.02
const SOLID_RIM: float = 0.04
## Ground may be uneven in ways no plane follows: for no more than so many of
## the ten thousand and more, and by no more than this, m.
const FEW: int = 4
const AT_MOST: float = 0.25
## The same for beds of loose stones, as a share of the thousands there are.
const FEW_BEDS: float = 0.002
## Of each figure at least so much of its height still shows; of a rock that
## comes out of the bedrock some may not.
const SHOWS: float = 0.15
## How far off a recipe's ground a piece may begin and still stand on it, m.
const ON_GROUND: float = 0.12
const CLEFT_NUMBERS: int = 14
const CLEFT_OUT: float = 6.5
const CLEFT_HIGH: float = 5.0
## A point or two of the grid may lie in a corner that is none.
const SPECKS: int = 8


func test_nothing_hangs_clear_of_sloping_ground() -> void:
	var count: int = 0
	var clear: PackedStringArray = PackedStringArray()
	var gone: PackedStringArray = PackedStringArray()
	for from_seed: int in WORLDS:
		var plan: SceneryPlan = new_plan(from_seed)
		for coord: Vector2i in coords(LOWEST, HIGHEST):
			for site: ScenerySite in plan.cell(coord).sites:
				var flat: Array[SceneryPiece] = SceneryRecipes.make(
					site.kind, site.from_seed, site.is_old
				)
				var pieces: Array[SceneryPiece] = site.pieces()
				for index: int in pieces.size():
					var piece: SceneryPiece = pieces[index]
					if piece.building >= 0 or flat[index].at.origin.y > ON_GROUND or (
						SceneryKit.is_raised(piece.module)
					):
						continue
					count += 1
					var seen: Vector2 = _look_at(plan.ground, site, pieces, index)
					var what: String = "%d %s %s at %v: %.2f" % [
						from_seed, site.kind, piece.module, (site.at * piece.at).origin, seen.x
					]
					if seen.x > CLEAR:
						clear.append(what)
						assert_lt(seen.x, AT_MOST, what)
					if seen.y < SHOWS and piece.module != SceneryFoot.ROCK:
						gone.append(what)
	gut.p("%d pieces, clear: %s; hardly to be seen: %s" % [count, clear, gone])
	assert_gt(count, 5000)
	assert_lte(clear.size(), FEW, "hang clear of the ground")
	assert_lte(gone.size(), FEW, "have gone into the ground")


## How far clear of the ground the part of its rim is that hangs highest, but
## for RIM_SHARE of it, m; and how much of its height still shows, as a share.
func _look_at(
	ground: TerrainGenerator, site: ScenerySite, pieces: Array[SceneryPiece], index: int
) -> Vector2:
	var piece: SceneryPiece = pieces[index]
	var there: Transform3D = site.at * piece.at
	var points: PackedVector3Array = PackedVector3Array()
	var arrays: Dictionary = SceneryKit.arrays(piece)
	for material: StringName in arrays:
		points.append_array(arrays[material][Mesh.ARRAY_VERTEX])
	var low: float = INF
	var high: float = -INF
	for point: Vector3 in points:
		low = minf(low, point.y)
		high = maxf(high, point.y)
	var rim: float = low + (RIM if SceneryKit.solids(piece).is_empty() else SOLID_RIM)
	var clear: PackedFloat32Array = PackedFloat32Array()
	var shows: float = -INF
	for point: Vector3 in points:
		if point.y > rim and point.y < high - 0.15:
			continue
		var at: Vector3 = there * point
		var over: float = at.y - ground.ground_height(at.x, at.z)
		shows = maxf(shows, over)
		if point.y <= rim:
			clear.append(over if over <= CLEAR or not _is_hidden(at, site, pieces, index) else 0.0)
	clear.sort()
	return Vector2(
		clear[floori((clear.size() - 1) * (1.0 - RIM_SHARE))], shows / maxf(high, 0.05)
	)


## Whether a point is inside what is solid of another piece.
func _is_hidden(
	at: Vector3, site: ScenerySite, pieces: Array[SceneryPiece], index: int
) -> bool:
	for other: int in pieces.size():
		if other == index:
			continue
		for solid: ScenerySolid in SceneryKit.solids(pieces[other]):
			var inside: Vector3 = ((site.at * solid.at).affine_inverse() * at).abs() - solid.half
			if maxf(inside.x, maxf(inside.y, inside.z)) < 0.05:
				return true
	return false


func test_no_cleft_in_a_crag_or_a_tor_holds_anybody() -> void:
	var gaps: RockGaps = RockGaps.new()
	for kind: StringName in [&"crag", &"tor"]:
		for number: int in CLEFT_NUMBERS:
			var rocks: Array[ScenerySolid] = []
			for piece: SceneryPiece in SceneryRecipes.make(kind, number * 101 + 7, number % 3 > 0):
				if piece.module == SceneryFoot.ROCK:
					rocks.append_array(SceneryKit.solids(piece))
			var found: PackedVector3Array = gaps.find(rocks, CLEFT_OUT, 0.0, CLEFT_HIGH)
			assert_lte(found.size(), SPECKS, "%s %d: %s" % [kind, number, found.slice(0, 4)])


## The finder itself: two blocks closer than a man, further apart, and corner
## to corner.
func test_a_cleft_is_found_where_there_is_one() -> void:
	var gaps: RockGaps = RockGaps.new()
	for case: Array in [[0.85, true], [1.3, false], [0.5, false]]:
		var blocks: Array[ScenerySolid] = []
		for side: float in [-1.0, 1.0]:
			blocks.append(ScenerySolid.make(
				Transform3D(Basis.IDENTITY, Vector3(side * (1.0 + case[0] * 0.5), 1.0, 0.0)),
				Vector3(1.0, 1.0, 1.2), KitWork.STONE
			))
		var found: int = gaps.find(blocks, 3.0, 0.0, 2.0).size()
		assert_eq(found > SPECKS, case[1], "%.2f m apart: %d" % [case[0], found])


## The beds of one crag keep their heights to each other on any slope.
func test_bedrock_is_one() -> void:
	var plan: SceneryPlan = new_plan(77)
	var count: int = 0
	for coord: Vector2i in coords(LOWEST, HIGHEST):
		for site: ScenerySite in plan.cell(coord).sites:
			if site.kind != &"crag":
				continue
			count += 1
			var flat: Array[SceneryPiece] = SceneryRecipes.make(
				site.kind, site.from_seed, site.is_old
			)
			var pieces: Array[SceneryPiece] = site.pieces()
			var moved: float = pieces[0].at.origin.y - flat[0].at.origin.y
			for index: int in pieces.size():
				if flat[index].at.origin.y < -SceneryFooting.BEDDED:
					assert_almost_eq(
						pieces[index].at.origin.y - flat[index].at.origin.y, moved, 0.001
					)
	assert_gt(count, 2)


func test_only_what_belongs_there_stands_on_a_point() -> void:
	var count: int = 0
	for from_seed: int in WORLDS:
		var plan: SceneryPlan = new_plan(from_seed)
		for coord: Vector2i in coords(LOWEST, HIGHEST):
			for site: ScenerySite in plan.cell(coord).sites:
				if not (rules.outbuildings.has(site.kind) or rules.hillside_kinds.has(site.kind)):
					continue
				count += 1
				var spot: Vector3 = site.at.origin
				spot.y = plan.ground.height_at(spot.x, spot.z)
				if SceneryHill.is_point(plan.ground, spot, SceneryOutbuilding.POINT):
					assert_has(rules.hilltop_kinds, site.kind, "%d at %v" % [from_seed, spot])
	assert_gt(count, 100)


## A bed of scree is one flat figure of many stones: at the brow of a hill it
## would stand out into the air.
func test_no_bed_of_stones_stands_out_over_a_brow() -> void:
	var plan: SceneryPlan = plan_of(77)
	var count: int = 0
	var clear: PackedStringArray = PackedStringArray()
	for coord: Vector2i in coords(LOWEST, HIGHEST):
		var found: Dictionary[StringName, PackedFloat32Array] = plan.scatter(
			coord, ScatterKit.STONES
		)
		for figure: StringName in [&"stone_scree", &"slate_shards"]:
			var floats: PackedFloat32Array = found.get(figure, PackedFloat32Array())
			var half: Vector3 = ScatterKit.BODY[figure] * 0.5
			for at: int in range(0, floats.size(), ScatterKit.FLOATS_EACH):
				count += 1
				var over: float = 0.0
				for share: Vector2 in SceneryFoot.ROUND:
					var rim: Vector3 = _point_of(floats, at, share.x * half.x, share.y * half.z)
					over = maxf(over, rim.y - plan.ground.ground_height(rim.x, rim.z))
				if over > AT_MOST:
					clear.append("%s at %v: %.2f" % [figure, _point_of(floats, at, 0.0, 0.0), over])
	gut.p("%d beds of stones, standing out: %s" % [count, clear])
	assert_gt(count, 5000)
	assert_lte(clear.size(), ceili(count * FEW_BEDS), "beds of stones in the air")


## Where the point (x, 0, z) of the instance that begins at `at` is, canonical.
func _point_of(floats: PackedFloat32Array, at: int, x: float, z: float) -> Vector3:
	return Vector3(
		floats[at] * x + floats[at + 2] * z + floats[at + 3],
		floats[at + 4] * x + floats[at + 6] * z + floats[at + 7],
		floats[at + 8] * x + floats[at + 10] * z + floats[at + 11]
	)
