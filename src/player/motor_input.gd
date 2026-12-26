class_name MotorInput
extends RefCounted
## What the motor needs to know for one physics step: the player's intent and
## what the body last touched. Plain data, so tests and other peers can fill
## it in without a scene.

## Desired horizontal direction in the same space as the velocity. Its
## length (up to 1) scales the target speed.
var wish_direction: Vector3 = Vector3.ZERO
## Horizontal unit vector the body faces.
var facing: Vector3 = Vector3.FORWARD
var wants_sprint: bool = false
var wants_crouch: bool = false
## True only on the step the jump input went down.
var jump_pressed: bool = false
## How far the weapon is raised to the eye, 0 to 1.
var aim_amount: float = 0.0
var on_floor: bool = true
var floor_normal: Vector3 = Vector3.UP
## Which way the face too steep to stand on looks that the body lies
## against; zero when there is none, and always while `on_floor`.
var steep_normal: Vector3 = Vector3.ZERO
## Whether the floor is really faces that the body is jammed between
## (WedgeHold), and how fast it was falling when they stopped it, m/s.
var is_wedged: bool = false
var caught_speed: float = 0.0
## False when something overhead stops the body standing up.
var can_stand: bool = true
## Share of the usual target speed, 0 to 1: below 1 for a moment after the
## body is hurt (the flinch).
var speed_scale: float = 1.0
## Whether both hands are full of something heavy: it is walked with, no
## faster than PlayerMovementSettings.carry_speed.
var is_carrying: bool = false


func is_on_steep() -> bool:
	return not steep_normal.is_zero_approx()


## Whether anything holds the body up: a floor, or a face it slides down.
func is_supported() -> bool:
	return on_floor or is_on_steep()


## Share of `wish_direction` that points along `facing`: 1 forward, -1 back.
func get_forward_share() -> float:
	if wish_direction.is_zero_approx():
		return 0.0
	return wish_direction.normalized().dot(facing)
