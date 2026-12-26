class_name ScenerySpot
extends RefCounted
## Looks for places where nothing solid of the scenery is in the way.

## From one ring of tries to the next, and from one try to the next in a
## ring, m; and how far it goes before it gives up.
const STEP: float = 1.0
const FURTHEST: float = 60.0


## The nearest place to `near` (canonical), on the ground, with nothing of
## `plan` within `radius` m; `near` itself, with a warning, if there is none.
static func find(plan: SceneryPlan, near: Vector3, radius: float) -> Vector3:
	var middle: Vector2 = Vector2(near.x, near.z)
	for ring: int in roundi(FURTHEST / STEP) + 1:
		var away: float = ring * STEP
		var tries: int = maxi(ceili(away * TAU / STEP), 1)
		for index: int in tries:
			var at: Vector2 = middle + Vector2.RIGHT.rotated(TAU * index / tries) * away
			if is_clear(plan, at, radius):
				return Vector3(at.x, plan.ground.ground_height(at.x, at.y), at.y)
	push_warning("No clear spot of %.1f m within %.0f m of %v" % [radius, FURTHEST, near])
	return Vector3(near.x, plan.ground.ground_height(near.x, near.z), near.z)


## Whether nothing solid of `plan` is within `radius` m of `at`, seen from
## above.
static func is_clear(plan: SceneryPlan, at: Vector2, radius: float) -> bool:
	var low: Vector2i = TerrainSettings.chunk_at(at.x - radius, at.y - radius)
	var high: Vector2i = TerrainSettings.chunk_at(at.x + radius, at.y + radius)
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			var here: SceneryCell = plan.cell(Vector2i(x, z))
			for index: int in here.boxes.size():
				if reaches(here.boxes[index], here.halves[index], at, radius):
					return false
	return true


## Whether any of a box comes nearer to `at` than `within` m, seen from above.
static func reaches(frame: Transform3D, half: Vector3, at: Vector2, within: float) -> bool:
	var middle: Vector2 = Vector2(frame.origin.x, frame.origin.z)
	if at.distance_to(middle) > within + half.length():
		return false
	var corners: PackedVector2Array = PackedVector2Array()
	for x: float in [-half.x, half.x]:
		for y: float in [-half.y, half.y]:
			for z: float in [-half.z, half.z]:
				var corner: Vector3 = frame * Vector3(x, y, z)
				corners.append(Vector2(corner.x, corner.z))
	var outline: PackedVector2Array = Geometry2D.convex_hull(corners)
	if Geometry2D.is_point_in_polygon(at, outline):
		return true
	for index: int in outline.size() - 1:
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(
			at, outline[index], outline[index + 1]
		)
		if at.distance_to(nearest) < within:
			return true
	return false
