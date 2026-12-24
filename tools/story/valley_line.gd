extends RefCounted
## For find_valley.gd: where along a way to put a line of Standing Men, as
## few as will do, so that from beside each the next is in sight and near
## enough to be heard, and the straight way to it is fit to walk. All places
## are canonical, x and z, m.

const Route: GDScript = preload("res://tools/story/valley_route.gd")
## One stands no further than this from the last, m: well inside what his hum
## reaches (hum_reach in src/story/content/ch1/feel.tres).
const FURTHEST: float = 90.0
const NEAREST: float = 45.0
## Places looked at along the way, and to each side of it, m.
const ALONG: float = 8.0
const ASIDE: Array[float] = [0.0, 7.0, -7.0]
const EYES: float = 1.62
## What has to be in sight of the next man: from here up, m.
const SEEN_FROM: float = 0.7
## A straight way with anything steeper is not used, degrees.
const TOO_STEEP: float = 30.0

var _ground: TerrainGenerator
var _route: Route


func _init(ground: TerrainGenerator, route: Route) -> void:
	_ground = ground
	_route = route


## The places from the first of `way` to its last, both included, or empty.
func along(way: PackedVector2Array) -> PackedVector2Array:
	var places: Array[PackedVector2Array] = _places(way)
	var flat: PackedVector2Array = []
	var rows: PackedInt32Array = []
	for row: int in places.size():
		for place: Vector2 in places[row]:
			flat.append(place)
			rows.append(row)
	var cost: PackedFloat32Array = []
	cost.resize(flat.size())
	cost.fill(INF)
	cost[0] = 0.0
	var before: PackedInt32Array = []
	before.resize(flat.size())
	before.fill(-1)
	for to: int in range(1, flat.size()):
		for from: int in to:
			var apart: float = flat[from].distance_to(flat[to])
			var is_last: bool = to == flat.size() - 1
			if cost[from] == INF or apart > FURTHEST or (apart < NEAREST and not is_last):
				continue
			if rows[from] == rows[to]:
				continue
			# One more man costs far more than a way that is a little steeper.
			var here: float = cost[from] + 1.0
			if here >= cost[to]:
				continue
			var steepest: float = _route.steepest_between(flat[from], flat[to])
			here += (steepest / TOO_STEEP) ** 3
			if steepest <= TOO_STEEP and here < cost[to] and sees(flat[from], flat[to]):
				cost[to] = here
				before[to] = from
	var found: PackedVector2Array = []
	var at: int = flat.size() - 1
	while at >= 0:
		found.append(flat[at])
		at = before[at]
	found.reverse()
	return found if found[0] == flat[0] else PackedVector2Array()


## Whether a man at `to` is in sight of someone who stands at `from`.
func sees(from: Vector2, to: Vector2) -> bool:
	return not _ground.cast(_above(from, EYES), _above(to, SEEN_FROM)).is_finite()


func _above(at: Vector2, height: float) -> Vector3:
	return Vector3(at.x, _ground.ground_height(at.x, at.y) + height, at.y)


func _places(way: PackedVector2Array) -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = [PackedVector2Array([way[0]])]
	for index: int in way.size() - 1:
		var from: Vector2 = way[index]
		var aside: Vector2 = from.direction_to(way[index + 1]).orthogonal()
		var steps: int = maxi(roundi(from.distance_to(way[index + 1]) / ALONG), 1)
		for step: int in range(1, steps + 1):
			var at: Vector2 = from.lerp(way[index + 1], float(step) / steps)
			var row: PackedVector2Array = []
			for off: float in ASIDE:
				row.append((at + aside * off).round())
			found.append(row)
	found[-1] = PackedVector2Array([way[-1]])
	return found
