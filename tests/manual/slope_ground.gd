class_name SlopeGround
extends RefCounted
## Finds places in the generated land for looking at an animal on it: ones
## that lean as steeply as asked and are otherwise as even as the land has
## them, and uneven ones. Points are canonical.

## A place is looked at over a square this far each way from its middle, m.
const REACH: int = 8
const STEP: int = 4
## Places are looked for this far apart, and out to this far, m.
const APART: int = 24
const NEAREST: float = 460.0
const FURTHEST: float = 2400.0
## A place leans as asked if it is within this of it, degrees.
const LEEWAY: float = 0.6


## One place: its middle, the way up it (a flat unit vector), how steep it is
## (degrees) and how far the ground strays from an even slope, m.
class Place:
	extends RefCounted
	var at: Vector3
	var up: Vector3
	var slope: float
	var stray: float


## The evenest place of each of `slopes` (degrees), then, last, the bumpiest
## that leans less than `bumpy_under` degrees and strays no more than
## `most_stray` m.
static func find(
	ground: TerrainGenerator, slopes: Array[float], bumpy_under: float = 8.0,
	most_stray: float = 1.0
) -> Array[Place]:
	var best: Array[Place] = []
	best.resize(slopes.size() + 1)
	var out: int = ceili(FURTHEST / APART)
	for x: int in range(-out, out):
		for z: int in range(-out, out):
			var at: Vector2 = Vector2(x, z) * APART
			if at.length() < NEAREST or at.length() > FURTHEST:
				continue
			var place: Place = look_at(ground, at)
			for index: int in slopes.size():
				if absf(place.slope - slopes[index]) > LEEWAY:
					continue
				if best[index] == null or place.stray < best[index].stray:
					best[index] = place
			var last: int = slopes.size()
			if place.slope >= bumpy_under or place.stray > most_stray:
				continue
			if best[last] == null or place.stray > best[last].stray:
				best[last] = place
	return best


## The even slope that fits the ground round `at` best.
static func look_at(ground: TerrainGenerator, at: Vector2) -> Place:
	var heights: Array[Vector3] = []
	var sum: float = 0.0
	var along_x: float = 0.0
	var along_z: float = 0.0
	var squares: float = 0.0
	for x: int in range(-REACH, REACH + 1, STEP):
		for z: int in range(-REACH, REACH + 1, STEP):
			var height: float = ground.height_at(at.x + x, at.y + z)
			heights.append(Vector3(x, height, z))
			sum += height
			along_x += height * x
			along_z += height * z
			squares += x * x
	var lean: Vector2 = Vector2(along_x, along_z) / squares
	var middle: float = sum / heights.size()
	var place: Place = Place.new()
	place.at = Vector3(at.x, ground.ground_height(at.x, at.y), at.y)
	place.slope = rad_to_deg(atan(lean.length()))
	place.up = Vector3(lean.x, 0.0, lean.y).normalized()
	for point: Vector3 in heights:
		var fitted: float = middle + point.x * lean.x + point.z * lean.y
		place.stray = maxf(place.stray, absf(point.y - fitted))
	return place
