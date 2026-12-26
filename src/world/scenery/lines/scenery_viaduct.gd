class_name SceneryViaduct
extends RefCounted
## Where a straight run of tramway crosses a hollow, and what carries it
## there: a viaduct of round arches over a deep one, a bridge of iron plates
## over a mere dip.
##
## Both are made of bays of 8 m that begin and end where the grid of 8 m does,
## and a straight runs along x or z: so each bay lies wholly in one chunk. The
## deck meets the ground at both ends: whoever can walk on to it can be
## followed there.

const BAY: float = KitLinesViaduct.BAY
## The deck may rise or fall this much from one bay to the next, m: a step
## nobody notices.
const STEP: float = 0.07
## A pier's height comes in steps of this; what is over goes into the ground.
const HEIGHT_STEP: float = 1.0
## Lower than this an arch has no room: the bay is solid.
const ARCH_LEAST: float = 4.7
const LEAST_BAYS: int = 5
const BAY_REACH: float = 4.0
const FALL_REACH: float = 4.2

## Where it begins, the way it runs, and so many bays.
var start: Vector2
var along: Vector2
var count: int
## How high the deck is at either end, m, canonical.
var ends: Vector2
var deepest: float
var is_arched: bool


## The best hollow on the way from `from`, `bays` times 8 m along `way`:
## between `least` and `most` m deep and at most `longest` bays long. `heights`
## is the ground at the ends of those bays. Null if there is none.
static func find(
	from: Vector2, way: Vector2, heights: PackedFloat32Array, least: float, most: float,
	longest: int
) -> SceneryViaduct:
	var best: SceneryViaduct = null
	var best_worth: float = 0.0
	for first: int in heights.size() - 1:
		var lowest: float = INF
		for last: int in range(first + 1, mini(first + longest, heights.size() - 1) + 1):
			var bays: int = last - first
			var rise: float = heights[last] - heights[first]
			lowest = minf(lowest, heights[last])
			if bays < 3 or absf(rise) > STEP * bays:
				continue
			# Most stretches are no hollow at all.
			if maxf(heights[first], heights[last]) - lowest < least:
				continue
			var depth: float = 0.0
			var is_over: bool = false
			for index: int in range(1, bays):
				var over: float = (
					heights[first] + rise * index / bays - heights[first + index]
				)
				depth = maxf(depth, over)
				is_over = is_over or over < 0.1
			if is_over or depth < least or depth > most:
				continue
			var worth: float = depth * 8.0 + bays
			if worth > best_worth:
				best_worth = worth
				best = SceneryViaduct.new()
				best.start = from + way * BAY * first
				best.along = way
				best.count = bays
				best.ends = Vector2(heights[first], heights[last])
				best.deepest = depth
	return best


func end() -> Vector2:
	return start + along * BAY * count


func deck_at(index: float) -> float:
	return lerpf(ends.x, ends.y, index / count)


func holds(at: Vector2) -> bool:
	var share: float = (at - start).dot(along) / BAY
	return share > 0.0 and share < count
