extends SceneryViewCase
## The drawn scenery: all of it there where the eye is and none of it twice,
## whatever way the eye got there, made a little at a time and within what it
## may cost.

## Faster than anyone runs, m/s.
const FAST: float = 12.0
## Small pieces of work in a frame while travelling so fast: 1 to 2 ms of it.
const PIECES_A_FRAME: int = 24
## Added to a view (contract): draws in all, thousands of triangles seen and
## casting.
const MOST: Vector3i = Vector3i(350, 600, 200)
## The hamlets and ruins of the third round are 40 thousand triangles of it.
const MOST_IN_BROWSER: Vector3i = Vector3i(250, 240, 60)


func test_nothing_is_done_where_nothing_is_drawn() -> void:
	stream()
	fill()
	view = SceneryView.new()
	add_child(view)
	await wait_process_frames(3)
	assert_null(view.rings())
	assert_false(manager.scenery.has_cell(FAR))
	assert_true(view.is_ready_round(on_ground(FAR)), "nobody waits for it")


func test_bare_land_is_ready_at_once() -> void:
	make_view()
	manager.scenery = null
	look_from(on_ground(FAR))
	view._process(TICK)
	assert_true(view.is_ready_round(on_ground(FAR)))


func test_it_is_ready_once_everything_is_there_and_only_there() -> void:
	make_view()
	var at: Vector3 = on_ground(FAR)
	look_from(at)
	assert_false(view.is_ready_round(at))
	view._process(TICK)
	assert_false(view.is_ready_round(at), "begun")
	draw_all()
	assert_false(view.is_ready_round(at + Vector3(200.0, 0.0, 0.0)), "elsewhere")
	assert_eq(view.find_children("*", "OmniLight3D", true, false).size(), 0, "the warm-up is over")


## Each mesh that is handed over costs a whole picture, and behind the darkness
## nobody sees it.
func test_behind_the_darkness_nothing_is_drawn_until_all_is_there() -> void:
	make_view()
	var at: Vector3 = on_ground(FAR)
	look_from(at)
	manager.is_covered = true
	view._process(TICK)
	assert_true(get_viewport().disable_3d)
	var drawn: int = 0
	var frames: int = 0
	while not view.is_ready_round(at) and frames < ENOUGH_STEPS:
		manager.frame_deadline = Time.get_ticks_usec() + 50000
		view._process(TICK)
		frames += 1
		drawn += 0 if get_viewport().disable_3d else 1
	assert_true(view.is_ready_round(at))
	assert_false(get_viewport().disable_3d, "what is shown now has been drawn")
	var settled: int = view.settings.settle_frames
	assert_between(drawn, settled, settled + view.settings.warm_frames + 2, "and little else was")
	look_from(on_ground(-FAR))
	view._process(TICK)
	assert_true(get_viewport().disable_3d, "put down elsewhere")
	manager.is_covered = false
	view._process(TICK)
	assert_false(get_viewport().disable_3d, "whoever sees the world sees it")
	manager.is_covered = true
	view._process(TICK)
	view.free()
	assert_false(get_viewport().disable_3d, "it leaves nothing dark behind")


func test_a_frame_without_time_does_one_piece_all_the_same() -> void:
	make_view()
	look_from(on_ground(FAR))
	give_no_time()
	for frame: int in ScatterKit.figures().size():
		view._process(TICK)
	assert_gt(view.rings().rings().size(), ScatterKit.figures().size())


## Of each figure, whatever of it the plan has within its reach is in exactly
## one ring at that distance, and in the shadows' as well as far as those go.
func test_everything_the_plan_has_is_drawn_exactly_once() -> void:
	make_view()
	look_from(on_ground(FAR, Vector2(11.0, -7.0)))
	draw_all()
	_assert_all_drawn()


func test_a_traveller_never_comes_to_where_something_is_missing() -> void:
	make_view()
	var at: Vector3 = on_ground(Vector2i(6, 0))
	look_from(at)
	draw_all()
	give_no_time()
	for frame: int in 1200:
		at.x += FAST * TICK
		look_from(at)
		for piece: int in PIECES_A_FRAME:
			view._process(TICK)
		if frame % 100 == 99:
			_assert_all_drawn()
			for place: PlaceView in view.places().views():
				place.away = place.middle().distance_to(Vector2(at.x, at.z))
				if not place.is_ready():
					fail_test("a place %.0f m off is not there" % place.away)


func test_travelling_uses_the_same_nodes_and_the_same_room() -> void:
	make_view()
	look_from(on_ground(FAR))
	draw_all()
	var places: int = view.places().views().size() + view.places().spare_count()
	for turn: int in 6:
		look_from(on_ground(FAR + Vector2i(turn * 12, 0)))
		draw_all()
	assert_lt(view.places().views().size() + view.places().spare_count(), places * 2)
	for ring: ScatterRing in view.rings().rings():
		for sheet: ScatterSheet in ring.sheets():
			var room: int = sheet.multimesh.instance_count
			assert_lte(sheet.shown(), room)
			assert_eq(sheet._floats.size() if sheet.visible else 0, room * 20 if sheet.visible else 0)


func test_what_is_culled_by_holds_all_of_it() -> void:
	make_view()
	look_from(on_ground(FAR))
	draw_all()
	for ring: ScatterRing in view.rings().rings():
		for sheet: ScatterSheet in ring.sheets():
			for at: Vector3 in _feet(sheet):
				var away: float = Vector2(at.x, at.z).distance_to(view._eye)
				if away <= ring.to and not sheet.custom_aabb.grow(0.01).has_point(at):
					fail_test("%s outside %s" % [at, sheet.custom_aabb])
					return
	pass_test("all inside")


func test_it_moves_with_the_origin() -> void:
	make_view()
	look_from(on_ground(FAR))
	draw_all()
	assert_true(WorldOrigin.update_origin(camera.global_position), "far enough to shift")
	assert_true(view.is_ready_round(on_ground(FAR)))
	assert_almost_eq(WorldOrigin.to_world(view.global_position), Vector3.ZERO, Vector3.ONE * 0.001)
	look_from(on_ground(FAR + Vector2i(9, 3)))
	draw_all()
	_assert_all_drawn()
	for place: PlaceView in view.places().views():
		var there: Vector3 = WorldOrigin.to_world(place.global_position)
		assert_almost_eq(there, place.frame.origin, Vector3.ONE * 0.01)


func test_another_world_starts_over() -> void:
	make_view()
	look_from(on_ground(FAR))
	draw_all()
	GameState.ground_seed = SEED + 1
	fill()
	view._process(TICK)
	assert_false(view.is_ready_round(on_ground(FAR)))
	assert_eq(_shown(), 0, "nothing of the old one")
	assert_eq(view.places().views().filter(
		func(place: PlaceView) -> bool: return place.is_near_there()).size(), 0)
	draw_all()
	_assert_all_drawn()


## Watching somebody else, or a scene from elsewhere: the camera is suddenly
## far off, and nobody hides it.
func test_a_camera_put_elsewhere_has_the_near_things_first() -> void:
	make_view()
	look_from(on_ground(FAR))
	draw_all()
	look_from(on_ground(FAR + Vector2i(40, 0)))
	var is_near_there: Callable = func() -> bool:
		return view.rings().rings().filter(
			func(ring: ScatterRing) -> bool: return ring.to <= 100.0
		).all(func(ring: ScatterRing) -> bool: return not ring.is_due(view._eye))
	view._process(TICK)
	assert_false(is_near_there.call())
	var steps: int = 0
	give_no_time()
	while not is_near_there.call() and steps < ENOUGH_STEPS:
		view._process(TICK)
		steps += 1
	var there: Vector3 = on_ground(FAR + Vector2i(40, 0))
	assert_false(view.is_made_round(there, view.settings.far_to), "the woods afar come later")
	gut.p("near things after %d steps" % steps)


func test_it_hurries_only_while_something_near_is_missing() -> void:
	make_view()
	look_from(on_ground(FAR))
	draw_all()
	var eye: Vector2 = view._eye
	# Only what is near is worth it: the skyline is not there yet.
	var near: float = view.settings.first_sight()
	assert_false(view.rings().is_late(eye, near))
	assert_false(view.rings().is_late(eye + Vector2(view.settings.least_slack, 0.0), near))
	assert_true(view.rings().is_late(eye + Vector2(300.0, 0.0), near))
	for in_browser: bool in [false, true]:
		var least: int = view.settings.least_usec(false, in_browser)
		assert_gt(view.settings.least_usec(true, in_browser), least)


func test_the_plain_mesh_gives_way_only_to_the_full_one() -> void:
	make_view()
	look_from(on_ground(FAR))
	draw_all()
	var near: int = 0
	for place: PlaceView in view.places().views():
		if place.is_small:
			continue
		if not place.is_near_there():
			assert_eq(place._far.visibility_range_begin, 0.0)
			continue
		near += 1
		assert_eq(place._far.visibility_range_begin, place.near_reach())
		for figure: MeshInstance3D in place._near:
			assert_eq(figure.visibility_range_end, place.near_reach())
			assert_eq(figure.custom_aabb, place._far.custom_aabb, "both by the same middle")
	assert_gt(near, 0)


func test_a_browser_leaves_out_some_litter_and_nothing_solid() -> void:
	make_view(true)
	look_from(on_ground(FAR))
	draw_all()
	var shares: Dictionary[StringName, float] = view.rings()._shares
	assert_has(shares, &"stick_heap")
	for figure: StringName in shares:
		assert_has(ScatterKit.DRAWN_ONLY, ScatterKit.layer_of(figure))
	_assert_all_drawn()


func test_things_put_down_by_hand_are_drawn_where_they_stand() -> void:
	make_view()
	var at: Vector2 = Vector2(1184.0, 672.0)
	var entry: SceneryEntry = SceneryEntry.new()
	entry.kind = SceneryKit.BOX
	entry.at = Vector3(at.x, 0.0, at.y)
	entry.size = Vector3(4.0, 3.0, 1.0)
	var layout: SceneryLayout = SceneryLayout.new()
	layout.fixed = SceneryArrangement.new()
	layout.fixed.entries = [entry]
	fill(layout)
	look_from(on_ground(FAR))
	draw_all()
	var here: Array[PlaceView] = view.places().views().filter(
		func(place: PlaceView) -> bool: return place.middle().distance_to(at) < 0.01
	)
	assert_eq(here.size(), 1, "seen from 500 m, beyond the planned chunks")


## Counted from the nodes; six ways round from three places in two worlds.
func test_no_view_costs_more_than_it_may() -> void:
	for in_browser: bool in [false, true]:
		var most: Vector3i = MOST_IN_BROWSER if in_browser else MOST
		make_view(in_browser)
		var worst: Vector3i = Vector3i.ZERO
		for coord: Vector2i in [FAR, Vector2i(-7, 5), Vector2i(3, -9)]:
			look_from(on_ground(coord))
			draw_all()
			for turn: int in 6:
				camera.rotation.y = turn * TAU / 6.0
				var tally: SceneryTally = SceneryTally.new(view, camera)
				worst.x = maxi(worst.x, tally.draws + tally.shadow_draws)
				worst.y = maxi(worst.y, tally.triangles / 1000)
				worst.z = maxi(worst.z, tally.shadow_triangles / 1000)
		gut.p("%s: worst %s of %s" % ["browser" if in_browser else "desktop", worst, most])
		assert_lte(worst.x, most.x, "draws")
		assert_lte(worst.y, most.y, "thousands of triangles")
		assert_lte(worst.z, most.z, "thousands of triangles that cast")
		view.free()
		manager.free()


func _shown() -> int:
	var count: int = 0
	for ring: ScatterRing in view.rings().rings():
		for sheet: ScatterSheet in ring.sheets():
			count += sheet.shown()
	return count


func _feet(sheet: ScatterSheet) -> PackedVector3Array:
	var found: PackedVector3Array = []
	for index: int in sheet.shown():
		var at: int = index * ScatterSheet.EACH
		found.append(Vector3(sheet._floats[at + 3], sheet._floats[at + 7], sheet._floats[at + 11]))
	return found


## Compares what the shader will draw of each figure with the plan. A plant that
## has thinned out by then counts for neither (test_scenery_reaches: none is left
## out sooner). The blocks of places and of lines are no scatter: no chunk is
## asked about those here (lines: test_lines_view).
func _assert_all_drawn() -> void:
	var canonical: Vector3 = WorldOrigin.to_world(camera.global_position)
	var eye: Vector2 = Vector2(canonical.x, canonical.z)
	var plan: SceneryPlan = manager.scenery
	var chunk: float = TerrainSettings.CHUNK_SIZE
	var asked: Dictionary = {}
	for ring: ScatterRing in view.rings().rings():
		if SceneryBlocks.FIGURES.has(ring.figures[0]) or LineBlocks.FIGURES.has(ring.figures[0]):
			continue
		assert_false(ring.is_late(eye), str(ring.figures))
		if ring._gathers_at.is_finite():
			continue
		var drawn: int = 0
		for sheet: ScatterSheet in ring.sheets():
			drawn += _count_drawn(sheet._floats, sheet.shown(), 1.0, ring, eye)
		var there: int = 0
		var layer: StringName = ScatterKit.layer_of(ring.figures[0])
		var low: Vector2i = Vector2i(((eye - Vector2.ONE * ring.to) / chunk).floor())
		var high: Vector2i = Vector2i(((eye + Vector2.ONE * ring.to) / chunk).floor())
		for x: int in range(low.x, high.x + 1):
			for z: int in range(low.y, high.y + 1):
				var key: Array = [x, z, layer]
				if not asked.has(key):
					asked[key] = plan.scatter(Vector2i(x, z), layer)
				for figure: StringName in ring.figures:
					there += _count(asked[key].get(figure, PackedFloat32Array()), figure, ring, eye)
		if drawn != there:
			fail_test("%s, %.0f to %.0f m: %d drawn of %d" % [
				ring.figures, ring.from, ring.to, drawn, there])
			return
	pass_test("all drawn once")


func _count(
	floats: PackedFloat32Array, figure: StringName, ring: ScatterRing, eye: Vector2
) -> int:
	var share: float = view.rings()._shares.get(figure, 1.0)
	return _count_drawn(floats, floats.size() / ScatterSheet.EACH, share, ring, eye)


func _count_drawn(
	floats: PackedFloat32Array, given: int, share: float, ring: ScatterRing, eye: Vector2
) -> int:
	var count: int = 0
	for index: int in given:
		var at: int = index * ScatterSheet.EACH
		var own: float = floats[at + ScatterTile.OWN_NUMBER]
		var away: float = Vector2(floats[at + 3], floats[at + 11]).distance_to(eye)
		var ends: float = ring.to * lerpf(ring.thins_from, 1.0, own)
		if away >= ring.from and away < ends and own <= share:
			count += 1
	return count
