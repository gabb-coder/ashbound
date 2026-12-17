class_name CameraShake
extends RefCounted
## A short rattle of the camera after a jolt: a shot of your own, or a round
## striking close by. Jolts add to an amount between 0 and 1 that drains
## away; the rattle's size goes with the square of that amount, so small
## jolts barely show and big ones are sharp. Holds no scene references.
##
## The rattle runs on time since the jolt, not on a clock of its own: with
## nothing left to drain it is still and starts again from the same place.

## How fast each axis rattles next to the others, and where in its swing it
## starts, so that the three never line up.
const RATES: Vector3 = Vector3(1.0, 1.31, 0.83)
const STARTS: Vector3 = Vector3(0.0, 1.7, 4.1)

## Rattles per second.
var frequency: float = 16.0
## Amount drained per second.
var decay: float = 4.0

var _amount: float = 0.0
var _phase: float = 0.0


func _init(shake_frequency: float = 16.0, shake_decay: float = 4.0) -> void:
	frequency = shake_frequency
	decay = shake_decay


## Adds a jolt, as a share of a full shake (0 to 1).
func add(jolt: float) -> void:
	_amount = clampf(_amount + maxf(jolt, 0.0), 0.0, 1.0)


func get_amount() -> float:
	return _amount


## Advances by `delta` seconds. Returns how far along each axis the camera
## is thrown, each from -1 to 1: x sideways, y up and down, z roll.
func step(delta: float) -> Vector3:
	_amount = maxf(_amount - decay * delta, 0.0)
	if _amount <= 0.0:
		_phase = 0.0
		return Vector3.ZERO
	_phase += delta * frequency
	var swing: Vector3 = Vector3(
		sin(TAU * _phase * RATES.x + STARTS.x),
		sin(TAU * _phase * RATES.y + STARTS.y),
		sin(TAU * _phase * RATES.z + STARTS.z),
	)
	return swing * (_amount * _amount)
