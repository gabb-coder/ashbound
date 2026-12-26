extends SceneryViewCase
## What a view costs in the minute in which the land comes up, second by second:
## no more than once all of it is there (test_scenery_view). The view decides how
## long it works in each frame; how much it does in that time is counted, and so
## the same on any machine.

const SECONDS: int = 60
const FRAMES_A_SECOND: int = 60
## Pieces of work done in 1 ms: rather fewer than were measured on one core of a
## server, for whoever is slower stands longer among the unjoined.
const PIECES_A_MS: float = 5.0
## Open land with the most houses round it, and where the game begins.
const FROM: Array[Vector3] = [Vector3(300.0, 0.0, 300.0), Vector3.ZERO]
const WAYS: int = 6
## Draws, thousands of triangles: as in test_scenery_view.
const MOST: Vector2i = Vector2i(350, 600)
const MOST_IN_BROWSER: Vector2i = Vector2i(250, 240)


func test_no_view_costs_more_while_the_land_comes_up() -> void:
	for in_browser: bool in [true, false]:
		for from: Vector3 in FROM:
			make_view(in_browser)
			fill(RULES.layout_of(false, SEED))
			var at: Vector3 = Vector3(from.x, manager.ground_height(from), from.z)
			var settings: SceneryViewSettings = view.settings
			look_from(at)
			_let_near_come(at)
			_watch(SceneryTime.new(settings, in_browser), settings, in_browser, at)
			view.free()
			manager.free()


func _let_near_come(at: Vector3) -> void:
	give_no_time()
	manager.is_covered = true
	view._process(TICK)
	for piece: int in ENOUGH_STEPS:
		if view.is_made_round(at):
			manager.is_covered = false
			return
		view._process(TICK)
	fail_test("what is near never came")


func _watch(
	time: SceneryTime, settings: SceneryViewSettings, in_browser: bool, at: Vector3
) -> void:
	var most: Vector2i = MOST_IN_BROWSER if in_browser else MOST
	var where: String = "%s, %s" % ["browser" if in_browser else "desktop", at.round()]
	var worst: Vector2i = Vector2i.ZERO
	var first: int = -1
	var owed: float = 0.0
	for frame: int in SECONDS * FRAMES_A_SECOND:
		owed += time.in_frame(
			settings, view._is_late(), view._turns.is_large_missing(), 0.0, false, TICK
		) / 1000.0 * PIECES_A_MS
		# However many pieces are done in it, a frame is a frame long.
		var delta: float = TICK
		while owed >= 1.0:
			owed -= 1.0
			view._process(delta)
			delta = 0.0
		if frame % FRAMES_A_SECOND == 0:
			worst = worst.max(_costs())
			if first < 0 and view.places().views().any(
				func(place: PlaceView) -> bool: return place.is_drawn_with_others
			):
				first = frame / FRAMES_A_SECOND
	gut.p("%s: at worst %s of %s, the first joined after %d s" % [where, worst, most, first])
	assert_lte(worst.x, most.x, where + ": draws")
	assert_lte(worst.y, most.y, where + ": thousands of triangles")


## The most there is to draw whichever way he looks.
func _costs() -> Vector2i:
	var worst: Vector2i = Vector2i.ZERO
	for turn: int in WAYS:
		camera.rotation.y = turn * TAU / WAYS
		var tally: SceneryTally = SceneryTally.new(view, camera)
		worst = worst.max(Vector2i(tally.draws + tally.shadow_draws, tally.triangles / 1000))
	return worst
