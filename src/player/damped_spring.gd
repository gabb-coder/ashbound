class_name DampedSpring
extends RefCounted
## A critically damped spring pulling a value back to zero: it returns as
## fast as it can without overshooting. Solved exactly, so the motion is the
## same at any frame rate.

var value: float = 0.0
var velocity: float = 0.0
## Stiffness in radians per second. Higher settles sooner.
var frequency: float = 10.0


func _init(spring_frequency: float = 10.0) -> void:
	frequency = spring_frequency


## Gives the value a shove, in units per second.
func push(impulse: float) -> void:
	velocity += impulse


## Advances by `delta` seconds, pulling towards `target`. Returns the value.
func step(delta: float, target: float = 0.0) -> float:
	var offset: float = value - target
	var carried: float = velocity + frequency * offset
	var decay: float = exp(-frequency * delta)
	value = target + (offset + carried * delta) * decay
	velocity = (velocity - frequency * carried * delta) * decay
	return value


func reset() -> void:
	value = 0.0
	velocity = 0.0
