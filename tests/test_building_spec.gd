extends GutTest
## A building written down in numbers comes out as walls as high as they say,
## with nothing in the way of anybody who comes through its openings.

const WALL: Dictionary = BuildingOpening.Wall
const STATE: Dictionary = BuildingOpening.State
## Between these a body meets a wall, m.
const KNEE: float = 0.5
const HEAD: float = 1.9
## How near an opening's edge a stone may stand out, m.
const EDGE: float = 0.12


func test_every_opening_can_be_walked_through() -> void:
	for spec: BuildingSpec in _yard():
		var solids: Array[ScenerySolid] = _solids(spec)
		for opening: BuildingOpening in spec.openings:
			if opening.sill > 0.0:
				continue
			var along: float = opening.from + EDGE
			while along < opening.to - EDGE:
				var where: Transform3D = BuildingWalls.frame(spec, opening.side, along)
				for high: float in [KNEE, 1.2, HEAD]:
					for out: float in [-0.6, 0.0, 0.6]:
						var at: Vector3 = where * Vector3(0.0, high, out)
						assert_false(
							_is_in(solids, at), "%.1f along side %d" % [along, opening.side]
						)
				along += 0.4


func test_a_wall_stands_everywhere_else_as_high_as_it_says() -> void:
	for spec: BuildingSpec in _yard():
		var solids: Array[ScenerySolid] = _solids(spec)
		for side: BuildingOpening.Wall in WALL.values():
			# The corners belong to the walls along x: they fall with those.
			var corner: float = 0.1 if BuildingWalls.is_along_x(side) else spec.wall_thickness + 0.1
			var along: float = corner
			while along < BuildingWalls.length(spec, side) - corner:
				var top: float = BuildingWalls.top_at(spec, side, along)
				if top > 0.0 and not _is_opening(spec, side, along):
					var where: Transform3D = BuildingWalls.frame(spec, side, along)
					for high: float in [-1.0, KNEE, top * 0.5, top - 0.5]:
						assert_true(
							_is_in(solids, where * Vector3(0.0, high, 0.0)),
							"%.1f along side %d, %.1f up" % [along, side, high]
						)
				along += 0.45


func test_a_window_is_too_high_to_climb_through_and_open_above_its_sill() -> void:
	var spec: BuildingSpec = _store()
	var solids: Array[ScenerySolid] = _solids(spec)
	var where: Transform3D = BuildingWalls.frame(spec, WALL.EAST, 4.7)
	assert_true(_is_in(solids, where * Vector3(0.0, 1.3, 0.0)))
	assert_false(_is_in(solids, where * Vector3(0.3, 1.9, 0.0)))
	assert_true(_is_in(solids, where * Vector3(0.0, 3.6, 0.0)), "its lintel")


func test_ways_out_are_counted_where_a_monster_fits() -> void:
	assert_eq(_store().ways_out(), 5)
	assert_eq(_shed().ways_out(), 2)
	var shut: BuildingSpec = BuildingSpec.new()
	assert_eq(shut.ways_out(), 0)
	shut.openings = [
		_opening(WALL.NORTH, 1.0, 2.2, 0.0, 2.1), _opening(WALL.EAST, 1.0, 3.4, 1.4, 2.4)
	]
	assert_eq(shut.ways_out(), 0, "one too narrow, one a window")
	shut.wall_tops = [Vector2(2.4, 2.4), Vector2(2.4, 2.4), Vector2.ZERO, Vector2(2.4, 2.4)]
	assert_eq(shut.ways_out(), 1, "a side that is not there")


func test_every_walled_inside_has_two_ways_out() -> void:
	for spec: BuildingSpec in _yard():
		assert_gte(spec.ways_out(), 2, "%s" % spec.footprint)
		assert_gt(spec.pieces().size(), 8, "%s" % spec.footprint)


func test_what_is_left_of_a_roof_hangs_over_everybodys_head() -> void:
	for spec: BuildingSpec in [_store(), _turned()]:
		var roof: Array[SceneryPiece] = BuildingRoof.pieces(spec)
		assert_gt(roof.size(), 2)
		for piece: SceneryPiece in roof:
			for solid: ScenerySolid in SceneryKit.solids(piece):
				var box: AABB = solid.at * AABB(-solid.half, solid.half * 2.0)
				assert_gt(box.position.y, 2.2, piece.module)
				assert_lt(box.end.y, spec.gable_height + 0.4, piece.module)


func test_the_same_numbers_make_the_same_building() -> void:
	var one: Array[SceneryPiece] = _store().pieces()
	var two: Array[SceneryPiece] = _store().pieces()
	assert_eq(one.size(), two.size())
	for index: int in one.size():
		assert_eq(one[index].module, two[index].module)
		assert_eq(one[index].at, two[index].at)
		assert_eq(one[index].size, two[index].size)
		assert_eq(one[index].variety, two[index].variety)
		assert_true(SceneryKit.has(one[index].module), one[index].module)


## Y8 of the stone works: eleven by twenty-four, its ridge along z.
func _store() -> BuildingSpec:
	var spec: BuildingSpec = BuildingSpec.new()
	spec.footprint = Vector2(11.0, 24.0)
	spec.wall_height = 5.0
	spec.wall_thickness = 0.7
	spec.ridge = BuildingSpec.Ridge.ALONG_Z
	spec.gable_height = 8.8
	spec.gable_left = Vector2(0.7, 1.0)
	spec.roof = BuildingSpec.Roof.TRUSSES
	spec.trusses = [17.4, 21.0]
	spec.openings = [
		_opening(WALL.WEST, 3.0, 6.4, 0.0, 3.8),
		_opening(WALL.WEST, 10.0, 13.4, 0.0, 99.0, STATE.FALLEN),
		_opening(WALL.WEST, 17.6, 21.0, 0.0, 3.8), _opening(WALL.EAST, 4.0, 5.4, 1.4, 3.4),
		_opening(WALL.EAST, 11.0, 17.0, 0.0, 99.0, STATE.BROKEN),
		_opening(WALL.NORTH, 4.0, 7.0, 0.0, 3.6),
	]
	return spec


## Y5: five by four, one side of it fallen.
func _shed() -> BuildingSpec:
	var spec: BuildingSpec = BuildingSpec.new()
	spec.footprint = Vector2(5.0, 4.0)
	spec.wall_height = 2.6
	spec.wall_thickness = 0.5
	spec.gable_height = 4.3
	spec.openings = [
		_opening(WALL.NORTH, 1.0, 3.2, 0.0, 2.2),
		_opening(WALL.EAST, 0.9, 3.5, 0.0, 99.0, STATE.FALLEN),
	]
	return spec


## The buildings of the stone works that have an inside, with their openings,
## and one more for what those do not try.
func _yard() -> Array[BuildingSpec]:
	var hall: BuildingSpec = _walled(Vector2(36.0, 12.0), 6.0, 10.8, 0.7)
	hall.openings = [
		_opening(WALL.SOUTH, 2.0, 5.0, 0.0, 4.2), _opening(WALL.SOUTH, 8.0, 11.0, 0.0, 4.2),
		_opening(WALL.SOUTH, 14.0, 17.0, 0.0, 4.2),
		_opening(WALL.SOUTH, 17.4, 25.0, 0.0, 99.0, STATE.FALLEN),
		_opening(WALL.SOUTH, 28.0, 31.0, 0.0, 4.2), _opening(WALL.NORTH, 3.0, 4.4, 1.4, 4.0),
		_opening(WALL.NORTH, 9.0, 10.4, 1.4, 4.0), _opening(WALL.EAST, 4.0, 7.4, 0.0, 4.0),
	]
	var lime: BuildingSpec = _walled(Vector2(12.0, 20.0), 5.0, 9.4, 0.6)
	lime.ridge = BuildingSpec.Ridge.ALONG_Z
	lime.gable_left = Vector2(1.0, 0.4)
	lime.openings = [
		_opening(WALL.WEST, 8.0, 12.0, 0.0, 3.8),
		_opening(WALL.EAST, 6.0, 11.0, 0.0, 99.0, STATE.FALLEN),
	]
	var lodge: BuildingSpec = _walled(Vector2(12.0, 8.0), 3.6, 7.0, 0.6)
	lodge.openings = [
		_opening(WALL.NORTH, 4.5, 7.5, 0.0, 2.8),
		_opening(WALL.EAST, 2.5, 5.5, 0.0, 99.0, STATE.FALLEN),
	]
	var tiles: BuildingSpec = _walled(Vector2(10.0, 18.0), 4.4, 8.2, 0.6)
	tiles.ridge = BuildingSpec.Ridge.ALONG_Z
	tiles.openings = [
		_opening(WALL.WEST, 7.0, 10.0, 0.0, 99.0, STATE.FALLEN),
		_opening(WALL.EAST, 3.0, 6.0, 0.0, 3.2),
		_opening(WALL.EAST, 11.0, 15.0, 0.0, 99.0, STATE.FALLEN),
	]
	return [_store(), _shed(), hall, lime, lodge, tiles, _turned()]


func _walled(footprint: Vector2, high: float, gable: float, thick: float) -> BuildingSpec:
	var spec: BuildingSpec = BuildingSpec.new()
	spec.footprint = footprint
	spec.wall_height = high
	spec.gable_height = gable
	spec.wall_thickness = thick
	return spec


## A roof along x, sheets on part of it, and one wall that falls away.
func _turned() -> BuildingSpec:
	var spec: BuildingSpec = BuildingSpec.new()
	spec.footprint = Vector2(12.0, 6.0)
	spec.wall_height = 3.0
	spec.wall_tops = [Vector2(3.0, 3.0), Vector2(3.0, 3.0), Vector2(3.0, 1.2), Vector2(3.0, 3.0)]
	spec.gable_height = 6.0
	spec.roof = BuildingSpec.Roof.SHEETS
	spec.roof_from = 1.0
	spec.roof_to = 6.0
	spec.openings = [
		_opening(WALL.SOUTH, 2.0, 5.0, 0.0, 2.3), _opening(WALL.NORTH, 7.0, 9.5, 0.0, 2.2),
	]
	return spec


func _opening(
	side: BuildingOpening.Wall, from: float, to: float, sill: float, head: float,
	state: BuildingOpening.State = STATE.WHOLE
) -> BuildingOpening:
	return RecipesStonePlaces.opening(side, from, to, sill, head, state)


func _solids(spec: BuildingSpec) -> Array[ScenerySolid]:
	var solids: Array[ScenerySolid] = []
	for piece: SceneryPiece in spec.pieces():
		solids.append_array(SceneryKit.solids(piece))
	return solids


func _is_opening(spec: BuildingSpec, side: BuildingOpening.Wall, along: float) -> bool:
	for opening: BuildingOpening in spec.openings:
		if opening.side == side and along > opening.from - EDGE and along < opening.to + EDGE:
			return true
	return false


func _is_in(solids: Array[ScenerySolid], at: Vector3) -> bool:
	for solid: ScenerySolid in solids:
		var own: Vector3 = (solid.at.affine_inverse() * at).abs()
		if own.x <= solid.half.x and own.y <= solid.half.y and own.z <= solid.half.z:
			return true
	return false
