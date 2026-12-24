class_name MonsterLeg
extends CollisionShape3D
## A monster's leg: the separation ray that holds its body up and steps it
## up low ledges. It is there only while its own body moves, so no other
## body ever meets it and no two legs (rays) are tested against each other,
## which the physics engine does not support and warns about.
##
## After each move it checks, with a ray query along itself, that the move
## left the body standing on what the leg reaches. Against one huge
## triangle (a sandbox-wide slab) the floor snap can carry the body its
## whole snap length down into the ground on the tick it meets a wall or
## another monster; the query finds that ground, and the root goes back on
## it. Running down a hill the snap can miss for a tick, and a body that then
## fell from rest would sail off the hill: it is kept on the ground instead
## while that is no further below it than the snap reaches.


## Whether the last carry() left the body standing: on its floor, or put back
## on the hill it was running down.
var standing: bool = false


func _ready() -> void:
	disabled = true


## Moves `body`, this leg's monster, by its velocity (move_and_slide), with
## the leg under it, and keeps it standing on the ground the leg reaches;
## `on_a_hill`, on ground that falls away under it too.
func carry(body: CharacterBody3D, on_a_hill: bool = false) -> void:
	var stood: bool = standing
	disabled = false
	body.move_and_slide()
	disabled = true
	standing = body.is_on_floor()
	if _stand(body, on_a_hill and stood and not standing):
		standing = true


## Puts `body` back on the ground if the move left the end of the leg, where
## its root stands, more than its safe margin below it; `lifted`, if it left
## it anywhere off it within the snap's reach. True if that found it ground.
func _stand(body: CharacterBody3D, lifted: bool) -> bool:
	var ray: SeparationRayShape3D = shape as SeparationRayShape3D
	if ray == null:
		return false
	var top: Vector3 = global_position
	var foot: Vector3 = top - body.up_direction * ray.length
	var end: Vector3 = foot - body.up_direction * (body.floor_snap_length if lifted else 0.0)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		top, end, body.collision_mask, [body.get_rid()]
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var sunk: float = ((hit.position as Vector3) - foot).dot(body.up_direction)
	if lifted or sunk > body.safe_margin:
		body.global_position += body.up_direction * sunk
	return lifted
