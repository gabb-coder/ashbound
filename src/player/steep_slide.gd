class_name SteepSlide
extends RefCounted
## How a body moves on a face too steep to stand on: it slides. Its weight
## pulls it down the face and the ground drags on it, harder the faster it
## goes, so that even on a cliff it settles at a speed a person could reach.
## It can lean to the side, but nothing it does takes it up.
##
## Holds no reference to the scene.


## The velocity for this physics step. `velocity` is what the body had after
## its last move and `input.steep_normal` the way the face looks; whatever of
## it points into or off the face is lost to the face.
static func step(
	velocity: Vector3, input: MotorInput, settings: PlayerMovementSettings, delta: float
) -> Vector3:
	var normal: Vector3 = input.steep_normal
	var down_face: Vector3 = Vector3.DOWN.slide(normal)
	var pull: float = settings.gravity * down_face.length()
	var down: Vector3 = down_face.normalized()
	var side: Vector3 = down.cross(normal)
	var lean: float = input.wish_direction.limit_length(1.0).dot(side) * settings.slide_steer
	var along: Vector3 = velocity.slide(normal)
	# By the speed it came with, so that it settles at the same one whatever
	# the length of a step.
	var drag: float = _drag(along.length(), pull, normal.y, settings)
	along += (down * pull + side * lean) * delta
	return along.normalized() * maxf(along.length() - drag * delta, 0.0)


## What the ground takes from a body moving at `speed` m/s, m/s². It starts
## as plain friction and grows with the square of the speed, until at
## `steep_slide_speed` it takes all that the pull of the slope gives.
static func _drag(
	speed: float, pull: float, normal_y: float, settings: PlayerMovementSettings
) -> float:
	var friction: float = settings.steep_friction * settings.gravity * normal_y
	var share: float = speed / settings.steep_slide_speed
	var drag: float = friction + maxf(pull - friction, 0.0) * share * share
	return minf(drag, maxf(pull, friction) + settings.steep_slide_braking)
