class_name SceneryFieldWall
extends RefCounted
## An old boundary that runs along the hillside, from a place or from nowhere: a
## dry stone wall, whole in parts, fallen in others, and gone where people have
## taken it down; or what fire has left of a hedge, clumps of charred stems and
## now and then a stump. Laid a few segments at a time.
##
## Which figures of the scatter it is made of depends on it alone. That a
## segment on the border of two chunks is only a heap of stones, and that
## there is none where something has to stay free, is settled when its chunk
## is planned.

## Length of a segment, m: ScatterKit's.
const SEGMENT: float = 2.0
## How often it looks which way the slope runs, in segments, how far to each
## side, m, and how much it turns towards that at once.
const LOOK_EVERY: int = 3
const LOOK_REACH: float = 5.0
const TURN: float = 0.35
## On ground more level than this it goes straight on.
const LEAST_SLOPE: float = 0.03
## It stays in one state for so many segments, and a breach that somebody has
## to find is never wider than this.
const SHORTEST_RUN: int = 2
const LONGEST_RUN: int = 9
const WIDEST_BREACH: int = 4
const WHOLE: StringName = &"wall_whole"
const LOW: StringName = &"wall_low"
const RUBBLE: StringName = &"wall_rubble"
const GONE: StringName = &""
const CLUMP: StringName = &"tree_thicket"
const STUMP: StringName = &"stump_torn"
## In these nobody gets through it.
const CLOSED: Array[StringName] = [WHOLE, LOW, CLUMP]
## Shares of a hedge that are closed and that are a row of stumps, one in
## every other segment.
const CLUMP_SHARE: float = 0.62
const STUMP_SHARE: float = 0.28

## Of each segment its two ends on the ground, one after the other, and its
## figure; those that are GONE are not in it.
var ends: PackedVector3Array = PackedVector3Array()
var figures: Array[StringName] = []
## Their numbers by the chunk their middle is in.
var by_chunk: Dictionary[Vector2i, PackedInt32Array] = {}
var from_seed: int
var is_hedge: bool

var _draw: RandomNumberGenerator = RandomNumberGenerator.new()
var _at: Vector3
var _along: Vector2
var _steepest: float
var _left: int
var _laid: int = 0
var _state: StringName = WHOLE
var _run_left: int
## How many closed segments there may still be before the next breach.
var _most_closed: int
var _closed: int = 0


## `along` (a unit vector) is the way it sets out from `start`.
func _init(plan: SceneryPlan, start: Vector2, along: Vector2, its_seed: int) -> void:
	from_seed = its_seed
	_along = along
	_draw.seed = from_seed
	is_hedge = _draw.randf() < plan.rules.hedge_share
	_state = CLUMP if is_hedge else WHOLE
	_most_closed = floori(plan.rules.wall_unbroken / SEGMENT)
	_steepest = SceneryRules.rise_at(plan.rules.wall_steepest)
	_left = floori(
		_draw.randf_range(plan.rules.wall_shortest, plan.rules.wall_longest) / SEGMENT
	)
	_run_left = _draw.randi_range(SHORTEST_RUN, LONGEST_RUN)
	_at = _on_ground(plan.ground, start)


## Lays up to `segments` more. Returns whether that was the last.
func step(plan: SceneryPlan, segments: int) -> bool:
	for segment: int in mini(segments, _left):
		if _laid % LOOK_EVERY == 0:
			_follow_slope(plan.ground)
		var to: Vector3 = _on_ground(plan.ground, Vector2(_at.x, _at.z) + _along * SEGMENT)
		var rise: float = absf(to.y - _at.y) / SEGMENT
		if rise > LEAST_SLOPE:
			# As long up the slope as it is on the level, or gaps would show.
			var across: float = SEGMENT / sqrt(1.0 + rise * rise)
			to = _on_ground(plan.ground, Vector2(_at.x, _at.z) + _along * across)
		if rise > _steepest:
			_left = 0
			return true
		_lay(plan.rules, to)
		_at = to
		_laid += 1
		_left -= 1
	return _left <= 0


func _lay(rules: SceneryRules, to: Vector3) -> void:
	_run_left -= 1
	var figure: StringName = _state
	if _run_left <= 0:
		_run_left = _draw.randi_range(SHORTEST_RUN, LONGEST_RUN)
		var before: StringName = _state
		_state = _next_state(rules)
		# It is whole nowhere right up to a gap: its end has slid down.
		if before == WHOLE and _state != WHOLE:
			figure = LOW
	_closed = _closed + 1 if CLOSED.has(figure) else 0
	if _closed >= _most_closed - 1 and CLOSED.has(_state):
		_run_left = _draw.randi_range(SHORTEST_RUN, WIDEST_BREACH)
		_state = GONE if is_hedge else RUBBLE
		figure = LOW if figure == WHOLE else figure
	if figure == GONE or (figure == STUMP and _laid % 2 == 0):
		return
	var middle: Vector3 = (_at + to) * 0.5
	var coord: Vector2i = TerrainSettings.chunk_at(middle.x, middle.z)
	var here: PackedInt32Array = by_chunk.get(coord, PackedInt32Array())
	here.append(figures.size())
	by_chunk[coord] = here
	figures.append(figure)
	ends.append(_at)
	ends.append(to)


func _next_state(rules: SceneryRules) -> StringName:
	var share: float = _draw.randf()
	if is_hedge:
		if share < CLUMP_SHARE:
			return CLUMP
		return STUMP if share - CLUMP_SHARE < STUMP_SHARE else GONE
	if share < rules.wall_whole_share:
		return WHOLE
	share -= rules.wall_whole_share
	if share < rules.wall_low_share:
		return LOW
	return RUBBLE if share - rules.wall_low_share < rules.wall_rubble_share else GONE


## Turns a little towards the contour, on whichever hand it is nearer.
func _follow_slope(ground: TerrainGenerator) -> void:
	var rise: Vector2 = Vector2(
		ground.height_at(_at.x + LOOK_REACH, _at.z) - ground.height_at(_at.x - LOOK_REACH, _at.z),
		ground.height_at(_at.x, _at.z + LOOK_REACH) - ground.height_at(_at.x, _at.z - LOOK_REACH),
	) / (2.0 * LOOK_REACH)
	if rise.length_squared() < LEAST_SLOPE * LEAST_SLOPE:
		return
	var contour: Vector2 = Vector2(-rise.y, rise.x).normalized()
	if contour.dot(_along) < 0.0:
		contour = -contour
	_along = _along.lerp(contour, TURN).normalized()


static func _on_ground(ground: TerrainGenerator, at: Vector2) -> Vector3:
	return Vector3(at.x, ground.ground_height(at.x, at.y), at.y)
