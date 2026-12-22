class_name BodyPlacement
extends RefCounted
## Puts a character's body somewhere else at once.
##
## A new position alone is a move to the physics engine: at its next tick it
## sweeps the body all the way there, against every triangle of the ground
## below. Over hundreds of metres that costs a tenth of a second in a browser,
## and until then a ray still meets the body where it was.


## Tells the physics engine that `body` is where its node is, and has not
## moved to get there. Call after setting its position.
static func settle(body: CharacterBody3D) -> void:
	var rid: RID = body.get_rid()
	# The engine takes the first place of a body that has just become a moving
	# one as where it is, not as a move. It has no other way to be told.
	PhysicsServer3D.body_set_mode(rid, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_mode(rid, PhysicsServer3D.BODY_MODE_KINEMATIC)
	PhysicsServer3D.body_set_state(
		rid, PhysicsServer3D.BODY_STATE_TRANSFORM, body.global_transform
	)
