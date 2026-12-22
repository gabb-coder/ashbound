class_name MonsterLeg
extends CollisionShape3D
## A monster's leg: the separation ray that holds its body up and steps it
## up low ledges. It is there only while its own body moves, so no other
## body ever meets it and no two legs (rays) are tested against each other,
## which the physics engine does not support and warns about.


func _ready() -> void:
	disabled = true


## Moves `body`, this leg's monster, by its velocity (move_and_slide), with
## the leg under it.
func carry(body: CharacterBody3D) -> void:
	disabled = false
	body.move_and_slide()
	disabled = true
