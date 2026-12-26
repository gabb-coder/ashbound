class_name Occlusion
extends RefCounted
## How much of the way from a sound to the listener the world blocks. Only
## level geometry (the World layer) is in the way; bodies are not.


## 0 for a clear way to 1 for one fully blocked. Positions are in local
## (scene) space.
static func measure(
	space: PhysicsDirectSpaceState3D,
	source: Vector3,
	listener: Vector3,
	settings: SoundPropagation,
) -> float:
	source += Vector3.UP * settings.source_lift
	var way: Vector3 = source - listener
	if way.length() <= settings.source_clearance:
		return 0.0
	var along: Vector3 = way.normalized()
	var side: Vector3 = along.cross(Vector3.UP)
	if side.is_zero_approx():
		side = along.cross(Vector3.RIGHT)
	side = side.normalized() * settings.side_reach
	var above: Vector3 = side.cross(along)

	var clearance: float = settings.source_clearance
	# From far off a wall that is not loaded changes little, and a line of a
	# kilometre crosses twenty chunks that may still have to be worked out.
	var is_far: bool = way.length() > settings.straight_line_distance
	var direct: bool = _is_blocked(space, listener, source, clearance, not is_far)
	if is_far:
		return 1.0 if direct else 0.0
	# A sound in plain view often comes off a surface, and a point beside it
	# may lie inside that surface: the lines to the sides then stop short of
	# where that could be.
	var side_clearance: float = clearance if direct else clearance + settings.side_reach
	var around: Array[Vector3] = [source + side, source - side, source + above]
	var blocked_around: int = 0
	for point: Vector3 in around:
		if _is_blocked(space, listener, point, side_clearance):
			blocked_around += 1
	var share_around: float = float(blocked_around) / around.size()
	return lerpf(share_around, 1.0 if direct else 0.0, settings.direct_weight)


## Whether the world is in the way from `listener` to `point`, not counting
## the last `clearance` metres. `far_solids` is as for WorldRay.cast().
static func _is_blocked(
	space: PhysicsDirectSpaceState3D, listener: Vector3, point: Vector3, clearance: float,
	far_solids: bool = true
) -> bool:
	var way: Vector3 = point - listener
	var reach: float = way.length() - clearance
	if reach <= 0.0:
		return false
	return WorldRay.is_blocked(space, listener, listener + way.normalized() * reach, far_solids)
