extends SceneryViewCase
## Running for a minute without a stop, from the moment the darkness has lifted
## (what it waits for that is large and not near is done by then):
## the woods and the houses before the runner are there well before he is, and do
## not come up where he looks. The view decides how long it works in each frame;
## how much it does in that time is counted, and so the same on any machine.

## As fast as anyone runs, m/s, and for how long, s.
const FAST: float = 6.2
const SECONDS: int = 60
const FROM: Vector3 = Vector3(300.0, 0.0, 300.0)
const WAY: Vector3 = Vector3(0.6, 0.0, 0.8)
## Pieces of work done in 1 ms: rather fewer than were measured on one core of a
## server (median 0.15 ms a piece).
const PIECES_A_MS: float = 5.0
## All that is large is there as near as this, m, once so many seconds are over:
## some seventy chunks have to be planned for it, and he runs on meanwhile.
const LARGE_TO: float = 250.0
const CATCHES_UP: int = 12
## Of the frames after that, those in which some of it is not.
const MOST_LATE: float = 0.01
const FRAMES_A_SECOND: int = 60

var _settings: SceneryViewSettings


func test_what_is_large_stays_ahead_of_a_runner() -> void:
	for in_browser: bool in [true, false]:
		make_view(in_browser)
		fill(RULES.layout_of(false, SEED))
		_let_near_come()
		var late: int = _run(SceneryTime.new(_settings, in_browser))
		var where: String = "browser" if in_browser else "desktop"
		var frames: int = (SECONDS - CATCHES_UP) * FRAMES_A_SECOND
		gut.p("%s: %d of %d frames with something large late" % [where, late, frames])
		assert_lt(float(late) / frames, MOST_LATE, where)
		view.free()
		manager.free()


func _let_near_come() -> void:
	look_from(FROM)
	_settings = view.settings
	give_no_time()
	view._process(TICK)
	for piece: int in ENOUGH_STEPS:
		if view.is_made_round(FROM):
			for ahead: int in roundi(_settings.ahead_time * PIECES_A_MS):
				view._process(TICK)
			return
		view._process(TICK)
	fail_test("what is near never came")


## Returns in how many frames something was late, the first seconds left out.
func _run(time: SceneryTime) -> int:
	var late: int = 0
	var owed: float = 0.0
	for frame: int in SECONDS * FRAMES_A_SECOND:
		var at: Vector3 = FROM + WAY * FAST * TICK * frame
		look_from(at)
		var spent: int = time.in_frame(
			_settings, view._is_late(), view._turns.is_large_missing(), 0.0, false, TICK
		)
		owed += spent / 1000.0 * PIECES_A_MS
		while owed >= 1.0:
			owed -= 1.0
			view._process(TICK)
		if frame >= CATCHES_UP * FRAMES_A_SECOND:
			late += 1 if _is_large_late(Vector2(at.x, at.z)) else 0
	return late


func _is_large_late(eye: Vector2) -> bool:
	return (
		view.rings().is_late(eye, LARGE_TO, true) or view.places().is_plain_late(LARGE_TO)
	)
