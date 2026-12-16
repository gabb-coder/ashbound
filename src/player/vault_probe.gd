class_name VaultProbe
extends RefCounted
## Looks for a ledge in front of a body that it could climb onto: an obstacle
## within reach, with a top between the vault heights and room to stand on it.

## No ledge found.
const NONE: float = -1.0
## How far past the obstacle's face to look for its top, in metres.
const TOP_INSET: float = 0.1
## Slack around the height limits, in metres.
const HEIGHT_MARGIN: float = 0.05
## The obstacle's face must be steeper than this to count as one.
const MAX_FACE_NORMAL_Y: float = 0.5

var settings: PlayerMovementSettings


func _init(movement_settings: PlayerMovementSettings) -> void:
	settings = movement_settings


## Height of the ledge above the body's feet in metres, or NONE. `facing` is
## the horizontal unit vector the body faces; `capsule` is its collider.
func find_ledge(body: CharacterBody3D, facing: Vector3, capsule: CapsuleShape3D) -> float:
	var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
	var feet: Vector3 = body.global_position
	var low: float = settings.vault_min_height - HEIGHT_MARGIN
	var chest: Vector3 = feet + Vector3.UP * low
	var face: Dictionary = _cast(space, chest, chest + facing * (capsule.radius + settings.vault_reach))
	if face.is_empty():
		return NONE
	var face_normal: Vector3 = face["normal"]
	if absf(face_normal.y) > MAX_FACE_NORMAL_Y:
		return NONE

	var face_position: Vector3 = face["position"]
	var over: Vector3 = face_position + facing * TOP_INSET
	over.y = feet.y + settings.vault_max_height + HEIGHT_MARGIN
	var top: Dictionary = _cast(space, over, Vector3(over.x, feet.y + low, over.z))
	if top.is_empty():
		return NONE
	var top_normal: Vector3 = top["normal"]
	var top_position: Vector3 = top["position"]
	if top_normal.y < settings.get_min_floor_normal_y():
		return NONE

	var height: float = top_position.y - feet.y
	var rise: float = height + settings.vault_clearance
	if body.test_move(body.global_transform, Vector3.UP * rise):
		return NONE
	var landing: Vector3 = face_position + facing * capsule.radius
	landing.y = top_position.y + settings.vault_clearance
	if not _has_room(space, body, capsule, landing):
		return NONE
	return height


func _cast(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, PhysicsLayers.WORLD))


## True when the body's collider fits with its feet at `feet_position`.
func _has_room(
	space: PhysicsDirectSpaceState3D,
	body: CharacterBody3D,
	capsule: CapsuleShape3D,
	feet_position: Vector3,
) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, feet_position + Vector3.UP * capsule.height / 2.0)
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	return space.intersect_shape(query, 1).is_empty()
