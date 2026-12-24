class_name StoryGroundChecks
extends RefCounted
## What the tests ask of the ground the story's places stand on.

const EYES: float = 1.62
## Of a man, this much has to show, m from his feet up.
const SHOWS_FROM: float = 0.7


static func flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


static func above(land: TerrainGenerator, at: Vector2, height: float) -> Vector3:
	return Vector3(at.x, land.ground_height(at.x, at.y) + height, at.y)


## Degrees from level.
static func slope(land: TerrainGenerator, at: Vector2) -> float:
	return rad_to_deg(acos(land.ground_normal(at.x, at.y).y))


static func is_in_sight(land: TerrainGenerator, from: Vector3, to: Vector3) -> bool:
	return not land.cast(from, to).is_finite()


## Why nobody would find the way from the man at `from` to the next at `to`:
## he is further than `furthest` m off, out of sight, or behind ground of
## `steepest` degrees or more. Empty when they would.
static func why_not_led(
	land: TerrainGenerator, from: Vector2, to: Vector2, furthest: float, steepest: float
) -> String:
	if from.distance_to(to) >= furthest:
		return "%.0f m off" % from.distance_to(to)
	if not is_in_sight(land, above(land, from, EYES), above(land, to, SHOWS_FROM)):
		return "out of sight"
	for step: int in 101:
		var at: Vector2 = from.lerp(to, step / 100.0)
		if slope(land, at) >= steepest:
			return "%.0f degrees at %s" % [slope(land, at), at]
	return ""
