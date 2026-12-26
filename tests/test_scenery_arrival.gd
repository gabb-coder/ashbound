extends SceneryViewCase
## What a player sees come after the darkness has lifted: the large things
## first, in few pieces of work, and none of them from one frame to the next.
## Counted in pieces, which are the same on any machine.

const YARD: Vector3 = Vector3.ZERO
const FAR_OUT: Vector3 = Vector3(900.0, 0.0, 800.0)
## Pieces of work from when the near things are there until all that is large
## is, nearer than 250 and than 600 m, by where the eye is. With everything in
## the order of how near it is they were 7100 and 18700 in the yard, 8900 and
## 22700 far out.
const REACHES: PackedFloat32Array = [250.0, 600.0]
const MOST_PIECES: Dictionary[Vector3, Vector2i] = {
	YARD: Vector2i(5500, 16500), FAR_OUT: Vector2i(6500, 19500),
}
## In so many something has grown up.
const SOME_PIECES: int = 2600
## Where the first chapter begins, more or less, and the pieces until the works in
## the yard are seen from there. The place itself did one piece in a frame.
const BY_THE_YARD: Vector3 = Vector3(0.0, 0.0, 180.0)
const MOST_FOR_THE_YARD: int = 1200
const WORKS: PackedScene = preload("res://src/world/yard/yard_works.tscn")
## Nothing seen grows by more than this share of itself in a frame.
const MOST_AT_ONCE: float = 0.05
const COVERS: Array[PackedScene] = [
	preload("res://src/ui/ground_veil.tscn"), preload("res://src/ui/story/opening_card.tscn"),
]


func test_large_things_come_before_all_others() -> void:
	for at: Vector3 in MOST_PIECES:
		make_view(true)
		fill(RULES.layout_of(false, SEED))
		_let_near_come(on_ground_at(at))
		var pieces: int = 0
		for index: int in REACHES.size():
			var most: int = MOST_PIECES[at][index]
			while not _is_large_there(REACHES[index]) and pieces < most:
				view._process(TICK)
				pieces += 1
			var where: String = "%s to %.0f m" % [at, REACHES[index]]
			gut.p("large things %s after %d pieces" % [where, pieces])
			assert_lt(pieces, most, where)
		view.free()
		manager.free()


func test_what_a_level_has_comes_with_them() -> void:
	make_view(true)
	fill(RULES.layout_of(false, SEED))
	var works: SceneryPlace = WORKS.instantiate()
	autofree(works)
	works.in_browser = true
	add_child(works)
	works.start_drawing()
	works.set_process(false)
	_let_near_come(on_ground_at(BY_THE_YARD))
	var pieces: int = 0
	while not _are_blocks_there(works, REACHES[0]) and pieces < MOST_FOR_THE_YARD:
		view._process(TICK)
		pieces += 1
	gut.p("the yard's works after %d pieces" % pieces)
	assert_between(pieces, 1, MOST_FOR_THE_YARD - 1)


func test_the_darkness_waits_a_little_for_them_and_not_long() -> void:
	make_view(true)
	var at: Vector3 = on_ground(FAR)
	look_from(at)
	manager.is_covered = true
	var spent: float = 0.0
	for frame: int in ENOUGH_STEPS:
		if view.is_ready_round(at):
			break
		var was_near_there: bool = view.rings() != null and view.is_made_round(at)
		manager.frame_deadline = 0
		var began: int = Time.get_ticks_usec()
		view._process(TICK)
		spent += (Time.get_ticks_usec() - began) / 1000.0 if was_near_there else 0.0
	assert_true(view.is_ready_round(at))
	assert_gt(spent, view.settings.ahead_time * 0.5, "it is used")
	assert_lt(spent, view.settings.ahead_time * 2.0 + 100.0, "and then that is all")
	assert_false(_is_large_there(600.0), "it does not wait for all of it")


func test_what_comes_late_grows_up() -> void:
	make_view(true)
	_let_near_come(on_ground(FAR))
	var stood: Dictionary[PlaceView, float] = {}
	var risen: int = 0
	for piece: int in SOME_PIECES:
		view._process(TICK)
		for place: PlaceView in view.places().views():
			if not place.is_far_there() or place.is_near_there() or place.is_drawn_with_others:
				continue
			var height: float = place._far.scale.y
			var before: float = stood.get(place, PlaceView.LEAST_RISEN)
			if place.away < view.settings.far_to and height - before > MOST_AT_ONCE:
				fail_test("%.2f higher in one frame, %.0f m off" % [height - before, place.away])
				return
			risen += 1 if height == 1.0 and before < 1.0 else 0
			stood[place] = height
	assert_gt(risen, 0, "and stands in the end")


func test_behind_the_darkness_it_stands_at_once() -> void:
	make_view(true)
	look_from(on_ground(FAR))
	manager.is_covered = true
	draw_all_covered()
	for place: PlaceView in view.places().views():
		assert_eq(place.risen, 1.0)
	for ring: ScatterRing in view.rings().rings():
		assert_true(ring.has_grown() or not ring.lists.is_there(view._eye, ring.to))


## Square by square of every ring: what stood when the darkness lifted goes on
## standing, and what came later is never there at once.
func test_what_stood_goes_on_standing_and_what_comes_grows() -> void:
	make_view(true)
	var at: Vector3 = on_ground(FAR)
	look_from(at)
	manager.is_covered = true
	for frame: int in ENOUGH_STEPS:
		if view.is_ready_round(at):
			break
		view._process(TICK)
	view._process(TICK)
	manager.is_covered = false
	give_no_time()
	var stood: Dictionary[ScatterRing, Dictionary] = _shares()
	var began: int = _squares_in(stood)
	for piece: int in MOST_PIECES[FAR_OUT].x:
		view._process(TICK)
		var now: Dictionary[ScatterRing, Dictionary] = _shares()
		for ring: ScatterRing in now:
			for square: Vector2 in now[ring]:
				var before: float = stood[ring].get(square, 0.0)
				var share: float = now[ring][square]
				var is_in_sight: bool = _is_drawn_in(ring, square)
				if share < before or is_in_sight and share - before > MOST_AT_ONCE:
					fail_test("%s: %.2f, then %.2f" % [ring.figures, before, share])
					return
		stood = now
	assert_gt(began, 0)
	assert_gt(_squares_in(stood), began, "something came")


func test_batches_grow_one_beside_the_other() -> void:
	var batches: LateBatches = LateBatches.new(1.0)
	var old: Vector2 = Vector2.ZERO
	batches.begin()
	assert_eq(batches.number_of(old, false), 0, "it was there")
	batches.change_over()
	assert_true(batches.is_whole())
	for count: int in LateBatches.MOST:
		batches.begin()
		assert_eq(batches.number_of(old, true), 0)
		for square: int in count + 1:
			assert_eq(batches.number_of(Vector2(square + 1, 0.0), true), square + 1)
		batches.change_over()
		assert_eq(batches.grown()[count], 0.0)
		batches.step(0.1, false)
	assert_gt(batches.grown()[0], batches.grown()[1])
	batches.begin()
	assert_eq(batches.number_of(old, true), 0)
	assert_eq(batches.number_of(Vector2(9.0, 9.0), true), 0, "no room: it stands")
	batches.change_over()
	assert_false(batches.is_whole())
	batches.step(TICK, true)
	assert_true(batches.is_whole(), "nobody sees it")
	batches.begin()
	assert_eq(batches.number_of(Vector2(9.0, 0.0), false), 0)
	assert_eq(batches.number_of(old, true), 0)
	batches.change_over()
	assert_eq(batches.grown(), Vector4.ONE)


func test_a_hidden_frame_has_more_time_and_a_seen_one_little() -> void:
	var settings: SceneryViewSettings = SceneryViewSettings.new()
	for in_browser: bool in [false, true]:
		var time: SceneryTime = SceneryTime.new(settings, in_browser)
		var least: int = settings.least_usec(false, in_browser)
		assert_eq(time.in_frame(settings, false, false, 0.0, false, TICK), least)
		assert_eq(time.in_frame(settings, false, false, 0.0, true, TICK), least, "all is there")
		assert_eq(
			time.in_frame(settings, true, false, 0.0, false, TICK),
			settings.least_usec(true, in_browser)
		)
		assert_gt(time.in_frame(settings, false, true, 0.0, true, TICK), least)
		assert_eq(
			time.in_frame(settings, false, false, 1.0, false, TICK),
			roundi(settings.dark_time * 1000.0)
		)


func test_whatever_hides_the_world_says_so() -> void:
	for scene: PackedScene in COVERS:
		var cover: Node = add_child_autofree(scene.instantiate())
		assert_true(cover.is_in_group(SceneryViewSettings.COVER_GROUP), scene.resource_path)
		assert_between(float(cover.call(&"cover_share")), 0.0, 1.0)


## Everything, as while the darkness stays down for good.
func draw_all_covered() -> void:
	view.settings = view.settings.duplicate()
	view.settings.ahead_time = 1.0e6
	for turn: int in ENOUGH_STEPS:
		manager.frame_deadline = Time.get_ticks_usec() + 50000
		view._process(TICK)
		if view.is_ready_round(WorldOrigin.to_world(camera.global_position)):
			return
	fail_test("it never came")


func on_ground_at(at: Vector3) -> Vector3:
	return Vector3(at.x, manager.ground_height(at), at.z)


## By pieces and not by time.
func _let_near_come(at: Vector3) -> void:
	look_from(at)
	give_no_time()
	view._process(TICK)
	for piece: int in ENOUGH_STEPS:
		if view.is_made_round(at):
			return
		view._process(TICK)
	fail_test("what is near never came")


## How much of its height what stands in each square has, by ring.
func _shares() -> Dictionary[ScatterRing, Dictionary]:
	var found: Dictionary[ScatterRing, Dictionary] = {}
	for ring: ScatterRing in view.rings().rings():
		var grown: Vector4 = ring._batches.grown()
		found[ring] = {}
		for square: Vector2 in ring._batches._drawn:
			var number: int = ring._batches._drawn[square]
			found[ring][square] = 1.0 if number == 0 else grown[number - 1]
	return found


static func _squares_in(shares: Dictionary[ScatterRing, Dictionary]) -> int:
	return shares.values().reduce(func(sum: int, one: Dictionary) -> int: return sum + one.size(), 0)


## Whether `ring` draws anything of the square at `corner`, past what is there
## before the world is shown.
func _is_drawn_in(ring: ScatterRing, corner: Vector2) -> bool:
	var area: Rect2 = Rect2(corner, Vector2.ONE * ring.lists.side)
	var nearest: float = RoundTheEye.nearest(area, view._eye)
	return (
		nearest >= view.settings.first_sight() and nearest < ring.to
		and RoundTheEye.furthest(area, view._eye) > ring.from
	)


func _are_blocks_there(place: SceneryPlace, within: float) -> bool:
	return place.blocks().all(func(block: PlaceView) -> bool:
		return (
			block.is_far_there() or block.is_near_there()
			or place._away_from(block, view._eye) > within
		))


## Whether every tree, wall and rock is drawn and every house as a plain mesh,
## as far as `within` m.
func _is_large_there(within: float) -> bool:
	for ring: ScatterRing in view.rings().rings():
		var casts: bool = ring.sheets()[0].cast_shadow == ScatterRing.SHADOWS_ONLY
		var layer: StringName = ScatterKit.layer_of(ring.figures[0])
		if not casts and not ScatterKit.DRAWN_ONLY.has(layer) and ring.is_due(view._eye, within):
			return false
	for site: ScenerySite in manager.scenery.sites_within(view._eye, within):
		if SceneryRecipes.SMALL_KINDS.has(site.kind):
			continue
		var there: Vector2 = Vector2(site.at.origin.x, site.at.origin.z)
		if not view.places().views().any(func(place: PlaceView) -> bool:
			return place.is_far_there() and place.middle().distance_to(there) < 0.1):
			return false
	return true
