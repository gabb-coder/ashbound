extends RefCounted
## For find_valley.gd: looks through the land of one seed for the places the
## story needs, first on a coarse grid, then on the ground itself. Heights
## are natural ones; all places are canonical, x and z, m.

## What the arch stands at, and the middle of what the lookout has to see.
const YARD: Vector2 = Vector2(0.0, -40.0)
## Spacing of the coarse grid, and its first and last corners.
const STEP: float = 20.0
const FROM: Vector2 = Vector2(-1100.0, -1640.0)
const TO: Vector2 = Vector2(1240.0, 240.0)
## Eyes above the ground, m (player_movement_settings: stand_eye_height).
const EYES: float = 1.62
## The yard's seven vents and the foot of its arch (sandbox.tscn).
const SEEN_FROM_HIGH_EAR: Array[Vector3] = [
	Vector3(6.5, 0.6, -17.0), Vector3(-7.0, 0.6, -20.0), Vector3(15.0, 0.6, -3.0),
	Vector3(-15.0, 0.6, 3.0), Vector3(1.0, 0.6, 11.0), Vector3(-20.0, 0.6, -38.0),
	Vector3(24.0, 0.6, -44.0), Vector3(0.0, 2.0, -72.0),
]
## How far the farm's middle is levelled, and what is looked at in it.
const FARM_RADIUS: float = 40.0
## Overlook to farm, m.
const RIFLE_NEAR: float = 90.0
const RIFLE_FAR: float = 150.0
const LEAST_ABOVE: float = 9.0
const MOST_ABOVE: float = 32.0


class Valley:
	var ground_seed: int
	var farm: Vector2
	var farm_level: float
	var overlook: Vector2
	var kennels: Vector2
	## Which way the gully runs, a unit vector.
	var gully: Vector2
	var kennels_level: float
	var high_ear: Vector2
	var high_ear_level: float
	var score: float = -INF
	var parts: Dictionary = {}


var ground: TerrainGenerator

var _wide: int
var _heights: PackedFloat32Array = []


func _init(ground_seed: int) -> void:
	ground = TerrainGenerator.new(preload("res://src/world/default_terrain.tres"), ground_seed)


## The best places in this land, or null if it lacks one of them.
func search() -> Valley:
	_fill_grid()
	var ears: Array = _best(_high_ears(), 3)
	if ears.is_empty():
		return null
	var farms: Array = _best(_farms(), 6)
	var best: Valley = null
	for farm: Array in farms:
		var gullies: Array = _gullies(farm[1])
		for ear: Array in ears:
			for gully: Array in gullies:
				var across: float = (gully[1] as Vector2).distance_to(ear[1])
				var loop: float = (
					YARD.distance_to(farm[1]) + (farm[1] as Vector2).distance_to(gully[1])
					+ across + (ear[1] as Vector2).distance_to(YARD)
				)
				if across < 450.0 or across > 950.0 or loop > 3500.0:
					continue
				var score: float = (
					farm[0] + gully[0] + ear[0] - absf(loop - 3000.0) / 100.0
				)
				if best == null or score > best.score:
					best = _describe(farm, gully, ear, score, loop)
	return best


func _describe(farm: Array, gully: Array, ear: Array, score: float, loop: float) -> Valley:
	var found: Valley = Valley.new()
	found.ground_seed = ground.ground_seed
	found.farm = farm[1]
	found.farm_level = farm[2]
	found.overlook = farm[3]
	found.kennels = gully[1]
	found.gully = gully[2]
	found.kennels_level = at_grid(gully[1])
	found.high_ear = ear[1]
	found.high_ear_level = at_grid(ear[1])
	found.score = score
	found.parts = {"farm": farm[0], "gully": gully[0], "ear": ear[0], "loop": loop}
	return found


## [score, place] of tops north-east from which all of the yard is in sight.
func _high_ears() -> Array:
	var found: Array = []
	_each(YARD, 950.0, 1250.0, 20.0, 65.0, func(at: Vector2) -> void:
		var height: float = at_grid(at)
		if height < 26.0 or at.distance_to(Vector2(656.0, -944.0)) < 140.0:
			return
		for out: float in [40.0, 80.0]:
			for bearing: int in 8:
				if at_grid(at + Vector2.from_angle(TAU * bearing / 8.0) * out) > height:
					return
		var eyes: Vector3 = Vector3(at.x, ground.ground_height(at.x, at.y) + EYES, at.y)
		for target: Vector3 in SEEN_FROM_HIGH_EAR:
			if not _sees_on_grid(eyes, target) or ground.cast(eyes, target).is_finite():
				return
		found.append([height / 6.0 - absf(at.distance_to(YARD) - 1100.0) / 60.0, at]))
	return found


## [score, place, level, overlook] of places on a hillside north-west, not too
## uneven to level, with somewhere above them to shoot down from.
func _farms() -> Array:
	var found: Array = []
	_each(YARD, 720.0, 880.0, -68.0, -25.0, func(at: Vector2) -> void:
		var lowest: float = INF
		var highest: float = -INF
		var sum: float = 0.0
		var count: int = 0
		for x: int in range(-2, 3):
			for z: int in range(-2, 3):
				var off: Vector2 = Vector2(x, z) * STEP
				if off.length() <= FARM_RADIUS + 1.0:
					var height: float = at_grid(at + off)
					lowest = minf(lowest, height)
					highest = maxf(highest, height)
					sum += height
					count += 1
		var level: float = sum / count
		if highest - lowest > 12.0 or level < 14.0:
			return
		# The last of the way there, from the yard, is uphill.
		var back: Vector2 = at.direction_to(YARD)
		var climb: float = level - at_grid(at + back * 200.0)
		if climb < 6.0 or at_grid(at + back * 100.0) > level + 1.0:
			return
		var overlook: Array = _overlook(at, level)
		if overlook.is_empty():
			return
		found.append([
			minf(climb, 18.0) / 3.0 + overlook[0] - (highest - lowest) / 2.0
			- absf(at.distance_to(YARD) - 800.0) / 40.0,
			at, level, overlook[1],
		]))
	return found


func _overlook(farm: Vector2, level: float) -> Array:
	var best: Array = []
	var near: float = RIFLE_NEAR
	while near <= RIFLE_FAR:
		for bearing: int in 24:
			var at: Vector2 = farm + Vector2.from_angle(TAU * bearing / 24.0) * near
			var above: float = at_grid(at) - level
			if above < LEAST_ABOVE or above > MOST_ABOVE:
				continue
			var eyes: Vector3 = Vector3(at.x, ground.ground_height(at.x, at.y) + EYES, at.y)
			var seen: int = 0
			for off: Vector2 in [Vector2.ZERO, Vector2(20, 0), Vector2(-20, 0), Vector2(0, 20), Vector2(0, -20)]:
				var spot: Vector2 = farm + off
				# Level there once it is a shelf, so only the way to its edge counts.
				if _sees_on_grid(eyes, Vector3(spot.x, level + 1.0, spot.y), FARM_RADIUS):
					seen += 1
			var score: float = above / 4.0 + seen - absf(near - 115.0) / 20.0
			if seen >= 4 and (best.is_empty() or score > best[0]):
				best = [score, at]
		near += 15.0
	return best


## [score, place, way it runs] of hollows with a wall to each side, on from
## the farm.
func _gullies(farm: Vector2) -> Array:
	var found: Array = []
	_each(farm, 500.0, 700.0, -15.0, 75.0, func(at: Vector2) -> void:
		if at.distance_to(YARD) < 850.0:
			return
		var height: float = at_grid(at)
		for turn: int in 6:
			var along: Vector2 = Vector2.from_angle(PI * turn / 6.0)
			var aside: Vector2 = along.orthogonal()
			var walls: float = minf(at_grid(at + aside * 60.0), at_grid(at - aside * 60.0)) - height
			var fall: float = maxf(
				absf(at_grid(at + along * 50.0) - height), absf(at_grid(at - along * 50.0) - height)
			)
			if walls >= 7.0 and fall <= 5.0:
				found.append([minf(walls, 18.0) / 2.0 - fall / 2.0
					- absf(at.distance_to(farm) - 600.0) / 40.0, at, along]))
	return _best(found, 4)


## Calls `look` with each point of the grid between `near` and `far` m from
## `middle`, on a bearing between two, degrees from north towards east.
func _each(
	middle: Vector2, near: float, far: float, first: float, last: float, look: Callable
) -> void:
	var low: Vector2 = ((middle - Vector2.ONE * far) / STEP).floor() * STEP
	var count: int = ceili(2.0 * far / STEP) + 1
	for row: int in count:
		for column: int in count:
			var at: Vector2 = low + Vector2(column, row) * STEP
			var way: Vector2 = at - middle
			var bearing: float = rad_to_deg(atan2(way.x, -way.y))
			if way.length() >= near and way.length() <= far and bearing >= first and bearing <= last:
				look.call(at)


func _sees_on_grid(from: Vector3, to: Vector3, spare: float = 0.0) -> bool:
	var steps: int = floori((Vector2(to.x - from.x, to.z - from.z).length() - spare) / STEP)
	for step: int in range(1, steps):
		var point: Vector3 = from.lerp(to, step * STEP / Vector2(to.x - from.x, to.z - from.z).length())
		if at_grid(Vector2(point.x, point.z)) > point.y:
			return false
	return true


func _fill_grid() -> void:
	_wide = roundi((TO.x - FROM.x) / STEP) + 1
	_heights.resize(_wide * _wide)
	var heights: PackedFloat32Array = _heights
	_heights = PackedFloat32Array()
	var deep: int = roundi((TO.y - FROM.y) / STEP) + 1
	_heights = ground.fill_rows(heights, _wide, 0, deep, FROM, STEP)


## Height of the grid's point nearest to `at`; far below for one outside it.
func at_grid(at: Vector2) -> float:
	var column: int = roundi((at.x - FROM.x) / STEP)
	var row: int = roundi((at.y - FROM.y) / STEP)
	if column < 0 or row < 0 or column >= _wide or at.y > TO.y:
		return -1000.0
	return _heights[row * _wide + column]


static func _best(found: Array, count: int) -> Array:
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return found.slice(0, count)
