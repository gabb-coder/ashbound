class_name WorldRay
extends RefCounted
## Straight lines through the world. Every ray that asks what is in the way
## of a round, an eye or a sound goes through here, not straight to the
## physics engine: the engine misses hills on a long ray, and it knows
## nothing of ground this peer has not loaded.
##
## Short rays at ground that is certainly loaded (a player's own feet) may
## ask the engine directly.

## Longest piece of a ray given to the physics engine, m across the ground.
## Godot 4.4 misses hits on a HeightMapShape3D when a ray crosses more than
## 16 of its cells, which are 1 m here.
const LONGEST_PIECE: float = 12.0

## The ground that is not loaded; null in a scene without streamed ground,
## where there are no height maps either and every ray is a single piece.
## Whoever sets it sets it back to null before that ground goes.
static var far_ground: FarGround = null

static var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


## What the line from `from` to `to` (local space) meets first, in the form
## of PhysicsDirectSpaceState3D.intersect_ray: empty for nothing. `mask` is
## in PhysicsLayers, `exclude` are bodies it passes through, and `areas`
## makes it meet areas (hitboxes) too. Ground that is not loaded counts as
## WORLD; its `collider` is FarGround.collider and its `rid` is empty.
static func cast(
	space: PhysicsDirectSpaceState3D,
	from: Vector3,
	to: Vector3,
	mask: int = PhysicsLayers.WORLD,
	exclude: Array[RID] = [],
	areas: bool = false,
) -> Dictionary:
	_query.collision_mask = mask
	_query.exclude = exclude
	_query.collide_with_areas = areas
	if far_ground == null or not mask & PhysicsLayers.WORLD:
		return _cast_piece(space, from, to)
	var world_from: Vector3 = WorldOrigin.to_world(from)
	if far_ground.is_over_pad(world_from, WorldOrigin.to_world(to)):
		# There is no height map on the pad, and nothing missing from it.
		return _cast_piece(space, from, to)
	var hit: Dictionary = _cast_pieces(space, from, to)
	var end: Vector3 = to if hit.is_empty() else hit["position"]
	var met: Vector3 = far_ground.cast(world_from, WorldOrigin.to_world(end))
	return _far_hit(met) if met.is_finite() else hit


## Whether level geometry or the ground is anywhere between `from` and `to`
## (local space).
static func is_blocked(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	return not cast(space, from, to).is_empty()


static func _cast_pieces(
	space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3
) -> Dictionary:
	var across: float = Vector2(to.x - from.x, to.z - from.z).length()
	var pieces: int = ceili(across / LONGEST_PIECE)
	if pieces <= 1:
		return _cast_piece(space, from, to)
	var start: Vector3 = from
	for piece: int in range(1, pieces + 1):
		var end: Vector3 = from.lerp(to, float(piece) / pieces)
		var hit: Dictionary = _cast_piece(space, start, end)
		if not hit.is_empty():
			return hit
		start = end
	return {}


static func _cast_piece(
	space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3
) -> Dictionary:
	_query.from = from
	_query.to = to
	return space.intersect_ray(_query)


## A hit on ground that is not loaded, at `met` (canonical).
static func _far_hit(met: Vector3) -> Dictionary:
	var collider: Object = far_ground.collider
	return {
		"position": WorldOrigin.to_local(met),
		"normal": far_ground.generator.ground_normal(met.x, met.z),
		"collider": collider,
		"collider_id": collider.get_instance_id() if collider != null else 0,
		"rid": RID(),
		"shape": 0,
		"face_index": -1,
	}
