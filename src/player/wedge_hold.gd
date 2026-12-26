class_name WedgeHold
extends RefCounted
## Tells a body that solids hold from one that falls, and works it loose. A
## body can end up jammed between faces no one of which it could stand on; it
## then falls for ever and gets nowhere. What is free to fall does fall, so one
## that has not for `wedge_seconds` may well be held (WedgeProbe looks whether
## it is), and what holds it is as good as a floor.
##
## One that cannot get off by moving is eased out to where there is room, no
## faster than `wedge_ease_speed`.
##
## Holds no reference to the scene.

var settings: PlayerMovementSettings
var is_held: bool = false
## How fast the body was falling when it was stopped, m/s. What it has asked
## for since then is a fall that never happened.
var caught_speed: float = 0.0
## How far the body has gone on the way out it is on, m; 0 when it is on none.
var eased: float = 0.0

## Seconds for which the body has got nowhere. A step on which it does get
## somewhere takes one off again: jammed, it can rattle between the faces.
var _stuck_seconds: float = 0.0
## What is left of the way out under way, m.
var _way_out: Vector3 = Vector3.ZERO


func _init(movement_settings: PlayerMovementSettings) -> void:
	settings = movement_settings


## Takes in one step of `delta` s in which the body was to go `wanted` m and
## went `moved` m. Returns whether it has got nowhere for long enough to be
## looked at.
func went(wanted: Vector3, moved: Vector3, delta: float) -> bool:
	if moved.dot(wanted) >= wanted.length_squared() * settings.wedge_least_share:
		caught_speed = maxf(-wanted.y / delta, 0.0)
		_stuck_seconds = maxf(_stuck_seconds - delta, 0.0)
	else:
		_stuck_seconds += delta
	return _stuck_seconds >= settings.wedge_seconds


## Starts over with watching whether the body gets anywhere.
func look_again() -> void:
	_stuck_seconds = 0.0


## The body is where it is for some other reason: it stands on real ground, or
## was put there.
func let_go() -> void:
	is_held = false
	caught_speed = 0.0
	ease_out(Vector3.ZERO)


## Starts easing the body out, to `way` m from where it is.
func ease_out(way: Vector3) -> void:
	_way_out = way
	eased = 0.0


func is_easing_out() -> bool:
	return not _way_out.is_zero_approx()


## How far the body is eased on in a step of `delta` s, m.
func next_ease(delta: float) -> Vector3:
	var step: Vector3 = _way_out.limit_length(settings.wedge_ease_speed * delta)
	_way_out -= step
	eased += step.length()
	return step
