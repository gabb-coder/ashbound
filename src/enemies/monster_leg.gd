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
## it.


func _ready() -> void:
	disabled = true


## Moves `body`, this leg's monster, by its velocity (move_and_slide), with
## the leg under it, and keeps it standing on the ground the leg reaches.
func carry(body: CharacterBody3D) -> void:
	disabled = false
	body.move_and_slide()
	disabled = true
	_stand(body)


## Puts `body` back on the ground if the move left the end of the leg, where
## its root stands, more than its safe margin below it.
func _stand(body: CharacterBody3D) -> void:
	var ray: SeparationRayShape3D = shape as SeparationRayShape3D
	if ray == null:
		return
	var top: Vector3 = global_position
	var foot: Vector3 = top - body.up_direction * ray.length
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		top, foot, body.collision_mask, [body.get_rid()]
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var sunk: float = ((hit.position as Vector3) - foot).dot(body.up_direction)
	if sunk > body.safe_margin:
		body.global_position += body.up_direction * sunk
