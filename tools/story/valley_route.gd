extends RefCounted
## For find_valley.gd: how one gets from place to place over a piece of
## ground on foot, taking the gentle way as people do, and how steep that is.
## All places are canonical, x and z, m.

## Spacing of the grid the way is looked for on, m.
const STEP: float = 10.0
const FROM: Vector2 = Vector2(-1150.0, -1650.0)
const TO: Vector2 = Vector2(1300.0, 250.0)
## Ground steeper than this is no way, degrees; the way is measured with a
## foot's step across it, where it can be a little steeper.
const TOO_STEEP: float = 27.0
## Ground this steep costs twice its length, degrees.
const TIRING: float = 12.0


class Leg:
	var points: PackedVector2Array = []
	var length: float = 0.0
	## Steepest ground trodden, degrees.
	var steepest: float = 0.0
	## All the metres gone up, and down.
	var climbed: float = 0.0
	var dropped: float = 0.0
	## Share of the way over ground steeper than 20 degrees.
	var steep_share: float = 0.0


var _ground: TerrainGenerator
var _grid: AStarGrid2D = AStarGrid2D.new()


func _init(ground: TerrainGenerator) -> void:
	_ground = ground
	var wide: int = roundi((TO.x - FROM.x) / STEP) + 1
	var deep: int = roundi((TO.y - FROM.y) / STEP) + 1
	var side: int = maxi(wide, deep)
	var heights: PackedFloat32Array = []
	heights.resize(side * side)
	heights = ground.fill_rows(heights, side, 0, deep, FROM, STEP)
	_grid.region = Rect2i(0, 0, wide, deep)
	_grid.cell_size = Vector2.ONE * STEP
	_grid.offset = FROM
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	for z: int in range(1, deep - 1):
		for x: int in range(1, wide - 1):
			var at: int = z * side + x
			var here: float = heights[at]
			var rise: float = maxf(
				maxf(absf(heights[at + 1] - here), absf(heights[at - 1] - here)),
				maxf(absf(heights[at + side] - here), absf(heights[at - side] - here)),
			) / STEP
			var degrees: float = rad_to_deg(atan(rise))
			if degrees > TOO_STEEP:
				_grid.set_point_solid(Vector2i(x, z))
			else:
				_grid.set_point_weight_scale(Vector2i(x, z), 1.0 + (degrees / TIRING) ** 2)


## The way from `from` to `to`, or null when there is none gentle enough.
func leg(from: Vector2, to: Vector2) -> Leg:
	var points: PackedVector2Array = _grid.get_point_path(_cell(from), _cell(to))
	if points.is_empty():
		return null
	var found: Leg = Leg.new()
	# Straight on wherever that is as gentle: nobody walks along a grid.
	var at: int = 0
	found.points.append(points[0])
	while at < points.size() - 1:
		var next: int = at + 1
		for further: int in range(mini(at + 12, points.size() - 1), at + 1, -1):
			if steepest_between(points[at], points[further]) <= _steepest_along(points, at, further) + 1.0:
				next = further
				break
		found.points.append(points[next])
		at = next
	_measure(found)
	return found


## Steepest ground trodden on the straight way, degrees.
func steepest_between(from: Vector2, to: Vector2) -> float:
	var steepest: float = 0.0
	var steps: int = maxi(ceili(from.distance_to(to) / 2.0), 1)
	for step: int in steps + 1:
		var at: Vector2 = from.lerp(to, float(step) / steps)
		steepest = maxf(steepest, slope_at(at))
	return steepest


func slope_at(at: Vector2) -> float:
	return rad_to_deg(acos(clampf(_ground.ground_normal(at.x, at.y).y, -1.0, 1.0)))


func _steepest_along(points: PackedVector2Array, first: int, last: int) -> float:
	var steepest: float = 0.0
	for index: int in range(first, last):
		steepest = maxf(steepest, steepest_between(points[index], points[index + 1]))
	return steepest


func _measure(found: Leg) -> void:
	var steep: int = 0
	var count: int = 0
	var before: float = _ground.ground_height(found.points[0].x, found.points[0].y)
	for index: int in found.points.size() - 1:
		var from: Vector2 = found.points[index]
		var to: Vector2 = found.points[index + 1]
		found.length += from.distance_to(to)
		var steps: int = ceili(from.distance_to(to))
		for step: int in range(1, steps + 1):
			var at: Vector2 = from.lerp(to, float(step) / steps)
			var height: float = _ground.ground_height(at.x, at.y)
			found.climbed += maxf(height - before, 0.0)
			found.dropped += maxf(before - height, 0.0)
			before = height
			var slope: float = slope_at(at)
			found.steepest = maxf(found.steepest, slope)
			steep += 1 if slope > 20.0 else 0
			count += 1
	found.steep_share = float(steep) / maxi(count, 1)


func _cell(at: Vector2) -> Vector2i:
	return Vector2i(((at - FROM) / STEP).round())
