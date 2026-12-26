extends LinesCase
## The ropeways and tramways over the open land: the same for every peer,
## whole across the borders of chunks, out of the way of what stays clear.


func test_a_line_is_the_same_whatever_was_asked_for_before_it() -> void:
	var first: SceneryPlan = plan_of(77)
	first.lines.finish(ROUND)
	var second: SceneryPlan = new_plan(77)
	# From the far corner inwards, and in small bites.
	for x: int in range(6, -8, -1):
		for z: int in range(6, -8, -1):
			second.lines.finish(Rect2(Vector2(x, z) * 128.0, Vector2.ONE * 128.0))
	second.lines.finish(ROUND)
	var ours: Array[SceneryLine] = first.lines.lines_in(ROUND)
	var theirs: Array[SceneryLine] = second.lines.lines_in(ROUND)
	assert_eq(ours.size(), theirs.size())
	assert_gt(ours.size(), 12)
	for index: int in ours.size():
		assert_eq(told(ours[index]), told(theirs[index]), "line %d" % index)


func test_a_chunk_has_its_part_of_a_line_whoever_plans_it_and_when() -> void:
	var line: SceneryTramway = _with_viaduct(77)
	var coords: Array[Vector2i] = []
	for coord: Vector2i in line.pieces:
		coords.append(coord)
	coords = coords.slice(0, 6)
	var forth: SceneryPlan = new_plan(77)
	var there: int = forth.digest(coords)
	coords.reverse()
	var back: SceneryPlan = new_plan(77)
	for coord: Vector2i in coords:
		back.cell(coord)
	coords.reverse()
	assert_eq(back.digest(coords), there)


func test_two_worlds_have_different_lines() -> void:
	assert_ne(told(ropeways(77)[0]), told(ropeways(4242)[0]))


func test_every_solid_lies_in_the_chunk_of_its_piece() -> void:
	for of_seed: int in FREE:
		for line: SceneryLine in lines_of(of_seed):
			for coord: Vector2i in line.pieces:
				var here: Rect2 = SceneryPlan.chunk_area(coord).grow(0.002)
				for piece: SceneryPiece in line.pieces[coord]:
					for solid: ScenerySolid in SceneryKit.solids(piece):
						var out: Vector3 = SceneryPlacing.extent(solid)
						var at: Vector2 = Vector2(solid.at.origin.x, solid.at.origin.z)
						var half: Vector2 = Vector2(out.x, out.z)
						if not here.encloses(Rect2(at - half, half * 2.0)):
							fail_test("%s at %v crosses a border" % [piece.module, piece.at.origin])
							return
	pass_test("none crosses")


func test_what_a_line_has_in_a_chunk_is_solid_there() -> void:
	var line: SceneryTramway = _with_viaduct(77)
	var bridge: SceneryViaduct = _viaduct_of(line)
	var at: Vector2 = bridge.start + bridge.along * SceneryViaduct.BAY * 2.5
	var cell: SceneryCell = plan_of(77).cell(TerrainSettings.chunk_at(at.x, at.y))
	assert_eq(cell.lines.size(), line.pieces[cell.coord].size())
	var highest: float = -INF
	for index: int in cell.boxes.size():
		var foot: Vector3 = cell.boxes[index].origin
		if Vector2(foot.x, foot.z).distance_to(at) < 5.0:
			highest = maxf(highest, top(cell, index))
	assert_gt(highest, bridge.deck_at(2.5) - 0.2, "its deck is there to be stood on")


func test_no_line_stands_where_it_must_stay_clear() -> void:
	for of_seed: int in FREE:
		var plan: SceneryPlan = plan_of(of_seed)
		var what: int = SceneryClearing.SOLID | SceneryClearing.SEEDED
		for line: SceneryLine in lines_of(of_seed):
			for piece: SceneryPiece in line.all_pieces():
				var at: Vector3 = piece.at.origin
				var coord: Vector2i = TerrainSettings.chunk_at(at.x, at.z)
				if SceneryKit.solids(piece).is_empty():
					continue
				assert_false(plan.ground.settings.is_pad(coord), "%s on the pad" % piece.module)
				if not plan.clearing.allows(
					Vector2(at.x, at.z), 1.0, plan.ground.ground_height(at.x, at.z), 1.0, what
				):
					fail_test("%s at %v" % [piece.module, at])


func test_no_place_stands_on_a_line() -> void:
	for of_seed: int in FREE:
		var plan: SceneryPlan = plan_of(of_seed)
		var sites: Array[ScenerySite] = plan.sites_within(Vector2.ZERO, 700.0)
		assert_gt(sites.size(), 12)
		for site: ScenerySite in sites:
			var at: Vector2 = Vector2(site.at.origin.x, site.at.origin.z)
			plan.lines.finish(Rect2(at, Vector2.ZERO).grow(site.radius))
			assert_false(
				plan.lines.touches(at, site.radius), "%s at %v" % [site.kind, site.at.origin]
			)


func test_the_story_has_no_lines_but_those_somebody_lays() -> void:
	assert_eq(lines_of(STORY_SEED).size(), rules.story_layout.lines.size())


func test_a_line_can_be_laid_by_hand_in_a_layout() -> void:
	var entry: SceneryLineEntry = SceneryLineEntry.new()
	entry.points = PackedVector2Array([Vector2(300.0, 40.0), Vector2(620.0, 90.0)])
	var layout: SceneryLayout = SceneryLayout.new()
	layout.lines = [entry]
	var plan: SceneryPlan = SceneryPlan.new(TerrainGenerator.new(TERRAIN, 77), rules, layout)
	plan.lines.finish(ROUND)
	var laid: Array[SceneryLine] = plan.lines.lines_in(ROUND)
	assert_eq(laid.size(), 1)
	assert_gt(laid[0].ropes.size(), 8)
	var coord: Vector2i = laid[0].pieces.keys()[0]
	assert_gt(plan.cell(coord).lines.size(), 0)


func test_an_arrangement_has_its_lines_in_its_own_frame() -> void:
	var rope: SceneryLineEntry = SceneryLineEntry.new()
	rope.points = PackedVector2Array([Vector2.ZERO, Vector2(120.0, 30.0)])
	var tram: SceneryLineEntry = SceneryLineEntry.new()
	tram.kind = SceneryLineEntry.Kind.TRAMWAY
	tram.points = PackedVector2Array([Vector2(0.0, 20.0), Vector2(40.0, 20.0), Vector2(60.0, 60.0)])
	var made: SceneryArrangement = SceneryArrangement.new()
	made.lines = [rope, tram]
	var modules: Array[StringName] = []
	for piece: SceneryPiece in made.pieces():
		modules.append(piece.module)
	assert_true(modules.has(&"tram_track"))
	assert_gt(made.ropes().size(), 0)
	var first: SceneryRopeway = made.laid_lines()[0]
	assert_almost_eq(first.supports()[0].frame.origin, Vector3.ZERO, Vector3.ONE * 0.001)


## A stranger looking round from nearly any open spot sees one of them well.
func test_hardly_any_land_is_far_from_a_line() -> void:
	for of_seed: int in FREE:
		var tall: PackedVector2Array = PackedVector2Array()
		for line: SceneryLine in lines_of(of_seed):
			for piece: SceneryPiece in line.all_pieces():
				if piece.size.y >= 6.0 and not SceneryKit.solids(piece).is_empty():
					tall.append(Vector2(piece.at.origin.x, piece.at.origin.z))
		var draw: RandomNumberGenerator = RandomNumberGenerator.new()
		draw.seed = of_seed
		var near: int = 0
		for spot: int in 100:
			var at: Vector2 = Vector2(draw.randf_range(-700, 700), draw.randf_range(-700, 700))
			for foot: Vector2 in tall:
				if at.distance_to(foot) < 340.0:
					near += 1
					break
		assert_gte(near, 90, "seed %d: %d of 100 spots" % [of_seed, near])


func _with_viaduct(of_seed: int) -> SceneryTramway:
	for line: SceneryTramway in tramways(of_seed):
		if _viaduct_of(line) != null:
			return line
	return null


static func _viaduct_of(line: SceneryTramway) -> SceneryViaduct:
	for bridge: SceneryViaduct in line.bridges.all:
		if bridge.is_arched:
			return bridge
	return null


## Whoever walks for hours does not carry every line of the world with him, and
## finds those he comes back to as they were.
func test_lines_are_let_go_of_on_a_long_walk_and_come_back_the_same() -> void:
	var plan: SceneryPlan = new_plan(77)
	var first: Rect2 = Rect2(-6400.0, 200.0, 800.0, 800.0)
	var before: Array[int] = _all_told(plan, first)
	assert_gt(before.size(), 0)
	var most: int = 0
	for row: int in 3:
		var from: Vector2 = Vector2(-6400.0, 200.0 + row * 1600.0)
		for step: int in 100:
			plan.lines.finish(Rect2(from + Vector2(step * 128.0, 0.0), Vector2.ONE * 1200.0))
			most = maxi(most, plan.lines.count())
	assert_lte(most, SceneryLines.REMEMBERED * 2)
	assert_gt(most, SceneryLines.REMEMBERED, "it was far enough to fill the first half")
	assert_false(plan.lines._lines.has(_number_at(plan, first)))
	assert_false(plan.lines._older.has(_number_at(plan, first)))
	assert_eq(_all_told(plan, first), before)


func _number_at(plan: SceneryPlan, area: Rect2) -> Vector3i:
	return plan.lines._numbers(area)[0]


func _all_told(plan: SceneryPlan, area: Rect2) -> Array[int]:
	var all: Array[int] = []
	for line: SceneryLine in plan.lines.lines_in(area):
		all.append(told(line))
	return all
