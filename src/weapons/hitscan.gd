class_name Hitscan
extends RefCounted
## Straight-line casts against level geometry and hitboxes, and the scatter
## of a shot within its cone.


static func cast(
	space: PhysicsDirectSpaceState3D,
	origin: Vector3,
	direction: Vector3,
	max_range: float,
	exclude: Array[RID] = [],
) -> HitscanResult:
	var along: Vector3 = direction.normalized()
	return cast_between(space, origin, origin + along * max_range, exclude)


## Casts along the straight piece from `from` to `to`: one piece of a
## round's flight.
static func cast_between(
	space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID] = []
) -> HitscanResult:
	var result: HitscanResult = HitscanResult.new()
	result.origin = from
	result.direction = from.direction_to(to)
	result.end_position = to

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, to, PhysicsLayers.HITSCAN_MASK, exclude
	)
	query.collide_with_areas = true
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		result.did_hit = true
		result.end_position = hit["position"]
		result.normal = hit["normal"]
		result.collider = hit["collider"]
	return result


## A random direction within `spread_degrees` of `direction`.
static func apply_spread(
	direction: Vector3, spread_degrees: float, rng: RandomNumberGenerator
) -> Vector3:
	var forward: Vector3 = direction.normalized()
	if spread_degrees <= 0.0:
		return forward
	var side: Vector3 = forward.cross(Vector3.UP)
	if side.is_zero_approx():
		side = forward.cross(Vector3.RIGHT)
	side = side.normalized()
	var off_axis: float = deg_to_rad(spread_degrees) * sqrt(rng.randf())
	return forward.rotated(side, off_axis).rotated(forward, rng.randf() * TAU)
