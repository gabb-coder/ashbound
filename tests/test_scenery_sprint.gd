extends SceneryViewCase
## Running over the open land with only a few small pieces of work for the
## scenery in every frame: what is near is there when the runner is, and hardly
## a piece takes long enough to be noticed. Counted, not timed as a whole: what
## a frame takes on a machine others use says more about them.

## As fast as anyone runs, m/s, and how far, m.
const FAST: float = 6.2
const FAR_ENOUGH: float = 100.0
const FROM: Vector3 = Vector3(300.0, 0.0, 300.0)
const WAY: Vector3 = Vector3(0.6, 0.0, 0.8)
## About what a browser four times slower than a desktop does in 2 ms.
const PIECES_A_FRAME: int = 5
const NEAR: float = 100.0
## Of all frames, those with a ring that near which should have been gathered
## anew.
const MOST_LATE: float = 0.02
## Of 20 pieces of work 19 take no longer than this, ms, on a desktop.
const MOST_FOR_ONE: float = 1.0
## Every run is the same to the last piece, so of each the faster counts: the
## other one may have been kept waiting by whoever else uses the machine.
const RUNS: int = 2
const AT_ONCE: int = 100


func test_what_is_near_keeps_up_with_a_runner() -> void:
	for in_browser: bool in [true, false]:
		var where: String = "browser" if in_browser else "desktop"
		var best: PackedFloat32Array = PackedFloat32Array()
		for run: int in RUNS:
			make_view(in_browser)
			fill(RULES.layout_of(false, SEED))
			_stand_at(FROM)
			var times: PackedFloat32Array = _run(where)
			for index: int in best.size():
				times[index] = minf(times[index], best[index])
			best = times
			view.free()
			manager.free()
		best.sort()
		var p95: float = best[int(best.size() * 0.95)]
		gut.p("%s: ms a piece: median %.2f, p95 %.2f, longest %.1f" % [
			where, best[best.size() / 2], p95, best[-1]
		])
		assert_lt(p95, MOST_FOR_ONE, where)


## Until the woods are there, by pieces and not by time.
func _stand_at(at: Vector3) -> void:
	look_from(at)
	give_no_time()
	view._process(TICK)
	for turn: int in ENOUGH_STEPS:
		if view.is_made_round(at, view.settings.turns[2]):
			return
		for piece: int in AT_ONCE:
			view._process(TICK)
	fail_test("the scenery was never drawn")


## Runs along the line. Returns how long each piece of work took, ms.
func _run(where: String) -> PackedFloat32Array:
	var times: PackedFloat32Array = PackedFloat32Array()
	var frames: int = 0
	var late: int = 0
	var way: float = 0.0
	while way < FAR_ENOUGH:
		way += FAST * TICK
		frames += 1
		var at: Vector3 = FROM + WAY * way
		look_from(at)
		for piece: int in PIECES_A_FRAME:
			var began: int = Time.get_ticks_usec()
			view._process(TICK)
			times.append((Time.get_ticks_usec() - began) / 1000.0)
		late += 1 if view.rings().is_late(Vector2(at.x, at.z), NEAR) else 0
	gut.p("%s: %d of %d frames with something near late" % [where, late, frames])
	assert_lt(float(late) / frames, MOST_LATE, where)
	return times
