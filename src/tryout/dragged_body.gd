class_name DraggedBody
extends RefCounted
## A person held by the shoulders: a stiff length from the shoulders to the
## soles, with the soles left lying until the length is taut and then trailing
## after. That alone swings the body round behind whatever pulls it. On level
## ground, in the space it is given in, metres.
##
## Pure: holds no scene references.

## The middle of the shoulders and the soles. Heights are above the ground.
var shoulders: Vector3 = Vector3.ZERO
var feet: Vector3 = Vector3.ZERO
## The way the body faces, from its shoulders to its feet, yaw in radians.
var facing: float = 0.0

var _length: float
var _back: float


## Standing at `at`, looking along `yaw`. `length` is shoulders to soles and
## `back` shoulders to hips.
func _init(at: Vector3, yaw: float, height: float, length: float, back: float) -> void:
	_length = length
	_back = back
	feet = at
	shoulders = at + Vector3.UP * height
	facing = yaw


## The shoulders go to `to`, `height` above the ground at `ground`.
func pull(to: Vector3, height: float) -> void:
	shoulders = Vector3(to.x, feet.y + height, to.z)
	var out: Vector3 = Vector3(feet.x - to.x, 0.0, feet.z - to.z)
	var distance: float = out.length()
	var taut: float = reach(height)
	if distance > taut:
		out *= taut / distance
		feet = Vector3(to.x + out.x, feet.y, to.z + out.z)
		distance = taut
	if distance < 0.001:
		return
	# Upright it does not matter where the feet are; the further it is over,
	# the more it lies the way it is pulled.
	var over: float = smoothstep(0.0, 0.6, distance / _length)
	facing = lerp_angle(facing, atan2(-out.x, -out.z), over)


## How far the feet can lie from under shoulders held `height` up.
func reach(height: float) -> float:
	return sqrt(maxf(_length * _length - height * height, 0.0001))


## Where the hips are: under the shoulders while there is room, and no lower
## than `lying` m above the ground.
func hips(lying: float) -> Vector3:
	var up: float = shoulders.y - feet.y
	var height: float = maxf(up - _back, lying)
	var drop: float = up - height
	var out: float = sqrt(maxf(_back * _back - drop * drop, 0.0))
	return Vector3(shoulders.x, feet.y + height, shoulders.z) + along() * out


## The way it faces, as a unit vector: from the shoulders to the feet.
func along() -> Vector3:
	return Vector3(-sin(facing), 0.0, -cos(facing))
