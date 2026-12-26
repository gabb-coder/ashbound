extends GutTest
## A machine with time to spare is found to have it, and one with little of it
## does not stumble for being asked.

const TICK: float = 1.0 / 60.0
const SETTINGS: SpareTimeSettings = preload(
	"res://src/world/scenery/view/default_spare_time.tres"
)
## The least and the most time in a frame, ms, as in a browser and on the desktop.
const LIMITS: Array[Vector2] = [Vector2(1.0, 3.0), Vector2(0.5, 4.0)]
## What a frame has left over after the least, ms.
const FREE: PackedFloat32Array = [1.0, 1.5, 2.0, 3.0]
## Half a minute, and so many of its frames may be late.
const FRAMES: int = 1800
const MOST_LATE: int = 18
## How far the time of a frame wavers by itself, ms.
const WAVERS: PackedFloat32Array = [0.0, 0.3]
## So many times that is what the longest of them waver by.
const TAIL: float = 3.0
const SEED: int = 5
## Frames behind the darkness, and those after it in which a machine that draws
## each of them in no more than it may has come to spend the most.
const DARK_FRAMES: int = 40
const SOON: int = 30


func test_the_time_grows_only_while_the_frames_stay_as_short() -> void:
	var spare: SpareTime = SpareTime.new(SETTINGS)
	assert_eq(spare.in_frame(TICK, 1.0, 3.0), 1.0, "it looks first")
	for frame: int in 60:
		spare.in_frame(TICK, 1.0, 3.0)
	assert_eq(spare.in_frame(TICK, 1.0, 3.0), 3.0)
	for frame: int in 10:
		spare.in_frame(TICK * 2.0, 1.0, 3.0)
	assert_eq(spare.in_frame(TICK * 2.0, 1.0, 3.0), 1.0, "and gives way")
	spare.arrive()
	for frame: int in 60:
		spare.in_frame(TICK * 2.0, 1.0, 3.0)
	assert_eq(spare.in_frame(TICK * 2.0, 1.0, 3.0), 3.0, "a slow machine is no slower by it")


func test_a_machine_with_little_to_spare_hardly_stumbles() -> void:
	for limits: Vector2 in LIMITS:
		for free: float in FREE:
			for wavers: float in WAVERS:
				var spare: SpareTime = SpareTime.new(SETTINGS)
				var told: Vector2 = _run(spare, limits, free, wavers)
				var what: String = "%s ms, %.1f free, wavers by %.1f" % [limits, free, wavers]
				gut.p("%s: %d late, %.2f ms a frame" % [what, told.x, told.y])
				assert_lte(told.x, float(MOST_LATE), what)
				var there_is: float = minf(limits.x + maxf(free - wavers * TAIL, 0.0), limits.y)
				assert_gt(told.y, lerpf(limits.x, there_is, 0.25), what + ": and uses some of it")


func test_what_it_learnt_lasts_until_it_is_elsewhere() -> void:
	var spare: SpareTime = SpareTime.new(SETTINGS)
	_run(spare, LIMITS[0], 1.0, 0.0)
	spare.begin()
	assert_eq(_run(spare, LIMITS[0], 1.0, 0.0, 120).x, 0.0, "something else is missing")
	spare.arrive()
	assert_gt(_run(spare, LIMITS[0], 1.0, 0.0, 120).x, 0.0, "it has to find out again")


## Behind the darkness nothing is drawn, and the ground takes far more of a frame:
## neither says what a frame of the world has to spare.
func test_nothing_is_learnt_behind_the_darkness() -> void:
	var view: SceneryViewSettings = SceneryViewSettings.new()
	for in_browser: bool in [false, true]:
		var most: int = view.least_usec(true, in_browser)
		var least: int = view.least_usec(false, in_browser)
		# Shorter than any frame that shows the world, and now and then a long one.
		for dark: Vector2 in [Vector2(TICK, TICK), Vector2(TICK, TICK * 4.0)]:
			var time: SceneryTime = SceneryTime.new(view, in_browser)
			for frame: int in DARK_FRAMES:
				var took: float = dark.y if frame % 10 == 9 else dark.x
				assert_eq(time.in_frame(view, false, true, 0.0, false, took, true), least)
			var spent: int = 0
			for frame: int in SOON:
				spent = time.in_frame(view, false, true, 0.0, false, TICK * 2.0)
			assert_eq(spent, most, "shown at last, dark frames %v" % dark)


## A screen that shows a frame at every tick or else at the next. Returns how
## many were late, and the mean time there was, ms.
func _run(
	spare: SpareTime, limits: Vector2, free: float, wavers: float, frames: int = FRAMES
) -> Vector2:
	var draw: RandomNumberGenerator = RandomNumberGenerator.new()
	draw.seed = SEED
	var others: float = TICK * 1000.0 - limits.x - free
	var last: float = TICK
	var late: int = 0
	var sum: float = 0.0
	for frame: int in frames:
		var spent: float = spare.in_frame(last, limits.x, limits.y)
		var took: float = (others + absf(draw.randfn(0.0, wavers)) + spent) / 1000.0
		last = TICK * maxi(ceili(took / TICK - 0.0001), 1)
		late += 1 if last > TICK * 1.5 else 0
		sum += spent
	return Vector2(late, sum / frames)
