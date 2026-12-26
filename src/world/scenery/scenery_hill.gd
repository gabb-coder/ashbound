class_name SceneryHill
extends RefCounted
## The hill a point of the land is on: where one comes out who goes straight up
## from there. Whoever starts on the same hill comes out at the same top, so
## that what it has only one of is told apart without asking any neighbour.

## Goes from point to point of a lattice so wide that no bump is a hill, m. At
## a top it looks this many times as far round: two tops of one ridge are one.
const STRIDE: int = 32
const LOOKS: int = 3
## Nobody climbs for longer than so many strides.
const MOST_STRIDES: int = 24
## The top itself is looked for between the points, m.
const FINER: Array[float] = [16.0, 8.0]
## The foot of a hill is the lowest ground this far from its top, m.
const FOOT_AT: float = 128.0
const ROUND: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1),
	Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
]

## Which one it is: the lattice point nearest to its top.
var number: Vector2i
var top: Vector3
## How high it stands over its foot, m.
var height: float

var _ground: TerrainGenerator


func _init(ground: TerrainGenerator, from: Vector2) -> void:
	_ground = ground
	number = Vector2i((from / STRIDE).round())
	var high: float = _height_of(number)
	for stride: int in MOST_STRIDES:
		var next: Vector2i = _higher_than(high)
		if next == number:
			break
		number = next
		high = _height_of(number)
	top = Vector3(number.x * STRIDE, high, number.y * STRIDE)
	for step: float in FINER:
		var middle: Vector3 = top
		for way: Vector2i in ROUND:
			var at: Vector3 = _on_ground(middle, way, step)
			top = at if at.y > top.y else top
	var low: float = top.y
	for way: Vector2i in ROUND:
		low = minf(low, _on_ground(top, way, FOOT_AT).y)
	height = top.y - low


## The height that is `share` of the way up from its foot, m.
func up(share: float) -> float:
	return top.y - height * (1.0 - share)


## Whether the ground falls away from `spot` to every side within `reach` m:
## what stands there sits on a point.
static func is_point(ground: TerrainGenerator, spot: Vector3, reach: float) -> bool:
	for off: Vector2 in SceneryTract.ROUND:
		if ground.height_at(spot.x + off.x * reach, spot.z + off.y * reach) >= spot.y:
			return false
	return true


## The highest of those next to `number`, or of those further off if none next
## to it is higher; or `number` itself.
func _higher_than(high: float) -> Vector2i:
	for look: int in LOOKS:
		var best: Vector2i = number
		var most: float = high
		for way: Vector2i in ROUND:
			var there: Vector2i = number + way * (look + 1)
			var over: float = _height_of(there)
			if over > most:
				best = there
				most = over
		if best != number:
			return best
	return number


func _height_of(point: Vector2i) -> float:
	return _ground.height_at(point.x * STRIDE, point.y * STRIDE)


func _on_ground(from: Vector3, way: Vector2i, step: float) -> Vector3:
	var x: float = from.x + way.x * step
	var z: float = from.z + way.y * step
	return Vector3(x, _ground.height_at(x, z), z)
