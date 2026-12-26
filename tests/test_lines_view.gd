extends SceneryViewCase
## Ropeways and tramways as they are drawn: in full near by, as blocks and
## arches from afar, their ropes in between, and never missing.

## Added to a view by all lines together (contract): draws and thousands of
## triangles, in a browser.
const MOST_IN_BROWSER: Vector2i = Vector2i(40, 45)
const EYES: Array[Vector2i] = [Vector2i(-7, -6), Vector2i(6, 7), Vector2i(3, -9)]


func test_what_stands_within_reach_is_drawn_from_afar() -> void:
	_make(true)
	look_from(on_ground(EYES[0]))
	draw_all()
	var eye: Vector2 = view._eye
	for figure: StringName in LineBlocks.FIGURES:
		var ring: ScatterRing = _ring_of(figure)
		var there: int = 0
		var lists: Dictionary[StringName, PackedFloat32Array] = LineBlocks.empty()
		var area: Rect2 = Rect2(eye, Vector2.ZERO).grow(ring.to + 20.0)
		manager.scenery.lines.finish(area)
		for line: SceneryLine in manager.scenery.lines.lines_in(area):
			for piece: SceneryPiece in line.all_pieces():
				LineBlocks.add(piece, lists)
		for at: int in range(0, lists[figure].size(), ScatterKit.FLOATS_EACH):
			var away: float = eye.distance_to(Vector2(lists[figure][at + 3], lists[figure][at + 11]))
			there += 1 if away >= ring.from and away < ring.to else 0
		var drawn: int = 0
		for sheet: ScatterSheet in ring.sheets():
			for index: int in sheet.shown():
				var at: int = index * ScatterSheet.EACH
				var foot: Vector2 = Vector2(sheet._floats[at + 3], sheet._floats[at + 11])
				var away: float = foot.distance_to(eye)
				drawn += 1 if away >= ring.from and away < ring.to else 0
		assert_gt(there, 0, figure)
		assert_eq(drawn, there, figure)


func test_near_by_every_piece_is_there_in_full() -> void:
	_make(false)
	look_from(on_ground(EYES[0]))
	draw_all()
	var eye: Vector2 = view._eye
	var seen: int = 0
	for place: PlaceView in view.places().views():
		for piece: SceneryPiece in place._pieces:
			if TramTrains.WAGONS.has(piece.module) or KitLinesTowers.TOWERS.has(piece.module):
				seen += 1
			if piece.module == &"tram_track" and place.middle().distance_to(eye) < 100.0:
				assert_true(place.is_near_there())
	assert_gt(seen, 0)


func test_the_ropes_round_the_eye_are_drawn_and_no_shadow_of_them() -> void:
	_make(false)
	look_from(on_ground(EYES[0]))
	draw_all()
	var ropes: RopeView = view.lines().ropes()
	assert_true(ropes.visible)
	assert_gt(ropes.multimesh.instance_count, 20)
	assert_eq(ropes.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	fill()
	view._process(TICK)
	assert_false(ropes.visible, "a world without any")


func test_lines_cost_no_more_than_their_share() -> void:
	var worst: Vector2i = Vector2i.ZERO
	for coord: Vector2i in EYES:
		_make(true)
		look_from(on_ground(coord))
		draw_all()
		for turn: int in 6:
			camera.rotation.y = turn * TAU / 6.0
			var all: SceneryTally = SceneryTally.new(view, camera)
			_hide_lines(true)
			var others: SceneryTally = SceneryTally.new(view, camera)
			_hide_lines(false)
			worst.x = maxi(
				worst.x, all.draws + all.shadow_draws - others.draws - others.shadow_draws
			)
			worst.y = maxi(worst.y, (
				all.triangles + all.shadow_triangles - others.triangles - others.shadow_triangles
			) / 1000)
		view.free()
		manager.free()
	gut.p("lines in a browser: worst %s of %s" % [worst, MOST_IN_BROWSER])
	assert_lte(worst.x, MOST_IN_BROWSER.x, "draws")
	assert_lte(worst.y, MOST_IN_BROWSER.y, "thousands of triangles")


func _make(in_browser: bool) -> void:
	make_view(in_browser)
	fill(RULES.free_layout)


func _ring_of(figure: StringName) -> ScatterRing:
	for ring: ScatterRing in view.rings().rings():
		if ring.figures.has(figure):
			return ring
	return null


func _hide_lines(is_hidden: bool) -> void:
	for figure: StringName in LineBlocks.FIGURES:
		_ring_of(figure).visible = not is_hidden
	for place: PlaceView in view.places().views():
		if not place._pieces.is_empty() and _is_of_a_line(place._pieces[0].module):
			place.visible = not is_hidden


static func _is_of_a_line(module: StringName) -> bool:
	var all: Array = []
	for theme: Variant in [
		KitLinesTowers, KitLinesPosts, KitLinesRopeway, KitLinesTram, KitLinesWagons,
		KitLinesViaduct, KitLinesFallen,
	]:
		all.append_array(theme.MODULES.keys())
	return all.has(module)
