class_name GroundWays
extends Resource
## The worn ways of one kind of world: what is laid down by hand, and how those
## that go on into the hills find their way there.
##
## A way that wanders is worked out from the land, so it is another one for
## every seed. It holds to the rules of TerrainGenerator (only + - * / and
## sqrt), so every peer gets the same one and scenery may keep off it.

## Turns it chooses between at every step, as cosine and sine: about 0, 11, 23
## and 28 degrees to either side. From whole-numbered triangles, so that they
## are the same number everywhere.
const TURNS: Array[Vector2] = [
	Vector2(1.0, 0.0),
	Vector2(99.0 / 101.0, 20.0 / 101.0), Vector2(99.0 / 101.0, -20.0 / 101.0),
	Vector2(12.0 / 13.0, 5.0 / 13.0), Vector2(12.0 / 13.0, -5.0 / 13.0),
	Vector2(15.0 / 17.0, 8.0 / 17.0), Vector2(15.0 / 17.0, -8.0 / 17.0),
]

## Ways that are here as well: the yard's, which every world has.
@export var also: GroundWays
@export var ways: Array[GroundWay] = []

@export_group("Wandering")
## Length of a step, m. Its corners are cut afterwards.
@export var stride: float = 56.0
## Pieces of a step whose slope is felt for. It looks two steps ahead, so as
## not to walk into the foot of a hill.
@export var feels: int = 4
## How much more a steep step costs than its slope, per square of the slope.
@export var steep_cost: float = 4.0
## It never heads further from where it set out than this, as a cosine: 0.4 is
## 66 degrees.
@export_range(0.0, 1.0) var least_onward: float = 0.4
## What it costs to turn away from the way it set out, against climbing one
## metre in one: a cart would rather go round a hill, but it is going somewhere.
@export var straying_cost: float = 0.03
## What it costs to bend, on the same scale.
@export var bending_cost: float = 0.03


## All its ways as they run over `ground`.
func worn_on(ground: TerrainGenerator) -> WornGround:
	var worn: WornGround = also.worn_on(ground) if also != null else WornGround.new()
	for way: GroundWay in ways:
		worn.add_line(way.points, way.wear_start, way.wear_end)
		if way.wanders_on > 0.0:
			worn.add_line(_wander(way, ground), way.wear_end, 0.0)
	return worn


## Where `way` goes on from its last point.
func _wander(way: GroundWay, ground: TerrainGenerator) -> PackedVector2Array:
	var at: Vector2 = way.points[-1]
	var first: Vector2 = (at - way.points[-2]).normalized()
	var heading: Vector2 = first
	var found: PackedVector2Array = [at]
	for step: int in ceili(way.wanders_on / stride):
		var best: Vector2 = heading
		var least: float = INF
		for turn: Vector2 in TURNS:
			var ahead: Vector2 = _turned(heading, turn)
			var cost: float = _cost(at, ahead, turn, first, ground)
			var after: float = INF
			for next: Vector2 in TURNS:
				after = minf(
					after, _cost(at + ahead * stride, _turned(ahead, next), next, first, ground)
				)
			if cost + after < least:
				least = cost + after
				best = ahead
		heading = best
		at += heading * stride
		found.append(at)
	return _cut_corners(found)


## What a step from `at` along `ahead` costs, by a turn of `turn`, for a way
## that set out along `first`.
func _cost(
	at: Vector2, ahead: Vector2, turn: Vector2, first: Vector2, ground: TerrainGenerator
) -> float:
	var onward: float = ahead.dot(first)
	if onward < least_onward:
		return INF
	return (
		_climb(at, ahead, ground)
		+ straying_cost * (1.0 - onward) + bending_cost * (1.0 - turn.x)
	)


static func _turned(heading: Vector2, turn: Vector2) -> Vector2:
	return Vector2(
		heading.x * turn.x - heading.y * turn.y, heading.x * turn.y + heading.y * turn.x
	)


## What it costs to climb or go down along the step from `at` along `ahead`:
## its slope, m per m, and more for what is steep.
func _climb(at: Vector2, ahead: Vector2, ground: TerrainGenerator) -> float:
	var before: float = ground.height_at(at.x, at.y)
	var sum: float = 0.0
	for piece: int in feels:
		var there: Vector2 = at + ahead * stride * (piece + 1.0) / feels
		var height: float = ground.height_at(there.x, there.y)
		sum += (height - before) * (height - before)
		before = height
	var slope: float = sqrt(sum * feels) / stride
	return slope + steep_cost * slope * slope


## The same line with each bend made into two of half the angle.
static func _cut_corners(line: PackedVector2Array) -> PackedVector2Array:
	var cut: PackedVector2Array = [line[0]]
	for index: int in range(1, line.size() - 1):
		cut.append(line[index].lerp(line[index - 1], 0.25))
		cut.append(line[index].lerp(line[index + 1], 0.25))
	cut.append(line[-1])
	return cut
