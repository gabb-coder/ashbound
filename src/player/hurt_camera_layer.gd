class_name HurtCameraLayer
extends RefCounted
## The camera's flinch when the player is hurt: the head is knocked away from
## the blow and springs back. A blow from ahead lifts the view, one from
## behind drops it, one from the side rolls it away, and the camera is
## pushed a little away from where the blow came from. The view's axis never
## turns: the crosshair at the centre of the screen and the sights stay on
## the line rounds fly (the head's), so nothing shows an aim the shots do
## not use.
##
## Each part is a critically damped spring given an impulse, so it rises,
## peaks once and settles without overshoot, the same at any frame rate. It
## is kept apart from CameraShake, whose clamp would flatten a big hit. It is
## cosmetic: the owner applies it to the Camera3D only, never to where shots
## go. Holds no scene references.

## Euler's number. A critically damped spring kicked with velocity v from
## rest peaks at v / (frequency * E), 1 / frequency seconds later, so kicks
## are scaled by frequency * E to make the peak the size asked for.
const E: float = 2.718281828459045

## View roll in radians: positive tilts the head to the left.
var roll: float = 0.0
## Camera offset in metres, in the camera's own space.
var offset: Vector3 = Vector3.ZERO

var _roll: DampedSpring = DampedSpring.new()
var _offset: Array[DampedSpring] = [DampedSpring.new(), DampedSpring.new(), DampedSpring.new()]


## Knocks the head for a hit of `strength` 0 to 1 (how hard it lands:
## PlayerHealthSettings.hurt_share). `source_direction` points from the blow
## to the eye, in camera space (-Z ahead, +X right); zero counts as a blow
## from straight ahead.
func kick(strength: float, source_direction: Vector3, settings: CameraRigSettings) -> void:
	strength = clampf(strength, 0.0, 1.0)
	if strength <= 0.0:
		return
	var away: Vector3 = Vector3.BACK
	if not source_direction.is_zero_approx():
		away = source_direction.normalized()
	var impulse: float = strength * settings.hurt_frequency * E
	var push: Vector3 = away * settings.hurt_max_offset
	push.y += away.z * settings.hurt_max_lift
	_roll.push(-away.x * deg_to_rad(settings.hurt_max_roll_degrees) * impulse)
	for axis: int in 3:
		_offset[axis].push(push[axis] * impulse)


## Advances by `delta` seconds and updates roll and offset.
func step(delta: float, settings: CameraRigSettings) -> void:
	roll = _advance(_roll, delta, settings)
	for axis: int in 3:
		offset[axis] = _advance(_offset[axis], delta, settings)


func _advance(spring: DampedSpring, delta: float, settings: CameraRigSettings) -> float:
	spring.frequency = settings.hurt_frequency
	return spring.step(delta)
