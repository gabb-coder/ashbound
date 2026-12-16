class_name VaultMove
extends RefCounted
## One climb over a ledge: straight up until the feet clear it, then forward
## over the top. Velocity is still built up and shed at a rate, never set.
##
## Holds no reference to the scene. It tracks its own progress from the
## velocity it asks for, so a body that gets blocked simply runs out of time.

var _settings: PlayerMovementSettings
var _direction: Vector3
var _rise_left: float
var _forward_left: float
var _seconds: float = 0.0


## `ledge_height` is how far the ledge is above the feet, in metres.
## `direction` is the horizontal unit vector pointing over it.
func _init(settings: PlayerMovementSettings, ledge_height: float, direction: Vector3) -> void:
	_settings = settings
	_direction = direction
	_rise_left = ledge_height + settings.vault_clearance
	_forward_left = settings.vault_forward_distance


## Returns the velocity for this physics step. Climbing and moving forward
## each change at their own rate, so starting over the top does not delay
## slowing the climb.
func step(velocity: Vector3, delta: float) -> Vector3:
	_seconds += delta
	var change: float = _settings.vault_acceleration * delta
	var over_the_edge: bool = _rise_left <= _settings.vault_clearance
	var forward_target: Vector3 = Vector3.ZERO
	if over_the_edge:
		forward_target = _direction * _settings.vault_forward_speed
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(
		forward_target, change
	)
	var vertical: float = move_toward(velocity.y, _rise_speed(velocity.y * delta), change)
	_rise_left -= vertical * delta
	if over_the_edge:
		_forward_left -= horizontal.dot(_direction) * delta
	return Vector3(horizontal.x, vertical, horizontal.z)


func is_done() -> bool:
	return _forward_left <= 0.0 or _seconds >= _settings.vault_max_seconds


## Climbing speed that can still be shed before the top is reached.
## `next_travel` is how far the body moves before the speed can change again.
func _rise_speed(next_travel: float) -> float:
	var room: float = maxf(_rise_left - maxf(next_travel, 0.0), 0.0)
	var stoppable: float = sqrt(2.0 * _settings.vault_acceleration * room)
	return minf(_settings.vault_rise_speed, stoppable)
