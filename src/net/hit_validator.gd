class_name HitValidator
extends RefCounted
## Host-side judgement of a hit claim. A client reports what it believes it
## hit; the host checks that the shot was possible from where the client says
## it fired, against the host's own view of the world.

enum Verdict {
	ACCEPTED,
	UNKNOWN_WEAPON,
	UNKNOWN_TARGET,
	TARGET_DEAD,
	UNKNOWN_ZONE,
	UNKNOWN_SHOOTER,
	ORIGIN_MISMATCH,
	TOO_FAST,
	BAD_VECTOR,
	OUT_OF_RANGE,
	OFF_AIM,
	NO_LINE_OF_SIGHT,
}

## Extra metres allowed on weapon range, for targets that moved since the shot.
const RANGE_TOLERANCE: float = 2.0
## How far outside the hitbox the claimed ray may pass, in metres. Covers the
## target being in a slightly different place on the host than on the client.
const AIM_TOLERANCE: float = 0.5
const DIRECTION_LENGTH_TOLERANCE: float = 0.01
## How far a claimed shot origin may be from where the host last saw the
## shooter, in metres. Covers eye height plus movement since the last update.
const ORIGIN_TOLERANCE: float = 4.0


## `origin` is in the host's local space; `direction` must be a unit vector.
static func validate(
	hitbox: Hitbox, origin: Vector3, direction: Vector3, weapon: WeaponData
) -> Verdict:
	if not origin.is_finite() or not direction.is_finite():
		return Verdict.BAD_VECTOR
	if absf(direction.length() - 1.0) > DIRECTION_LENGTH_TOLERANCE:
		return Verdict.BAD_VECTOR

	var to_hitbox: Vector3 = hitbox.global_position - origin
	if to_hitbox.length() > weapon.max_range + RANGE_TOLERANCE:
		return Verdict.OUT_OF_RANGE

	var distance_along_ray: float = to_hitbox.dot(direction)
	var miss_distance: float = (to_hitbox - direction * distance_along_ray).length()
	if distance_along_ray <= 0.0 or miss_distance > hitbox.radius + AIM_TOLERANCE:
		return Verdict.OFF_AIM

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin, hitbox.global_position, PhysicsLayers.WORLD
	)
	var space: PhysicsDirectSpaceState3D = hitbox.get_world_3d().direct_space_state
	if not space.intersect_ray(query).is_empty():
		return Verdict.NO_LINE_OF_SIGHT
	return Verdict.ACCEPTED
