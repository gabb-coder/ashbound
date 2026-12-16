class_name PlayerMotor
extends RefCounted
## Turns movement intent into a velocity, one physics step at a time.
##
## Holds no reference to the scene, so the same code can run for the local
## player now and for prediction or host-side checks later.

var settings: PlayerMovementSettings

var _coyote_left: float = 0.0
var _jump_buffer_left: float = 0.0


func _init(movement_settings: PlayerMovementSettings) -> void:
	settings = movement_settings


## `wish_direction` is the desired horizontal direction in the same space as
## `velocity`; its length (up to 1) scales the target speed. `jump_pressed` is
## true only on the step the jump input went down.
func step(
	velocity: Vector3,
	wish_direction: Vector3,
	sprinting: bool,
	jump_pressed: bool,
	on_floor: bool,
	delta: float,
) -> Vector3:
	var result: Vector3 = velocity
	result.y = _step_vertical(velocity.y, jump_pressed, on_floor, delta)

	var direction: Vector2 = Vector2(wish_direction.x, wish_direction.z).limit_length(1.0)
	var speed: float = settings.sprint_speed if sprinting else settings.walk_speed
	var horizontal: Vector2 = Vector2(velocity.x, velocity.z).move_toward(
		direction * speed, _horizontal_rate(direction, on_floor) * delta
	)
	result.x = horizontal.x
	result.z = horizontal.y
	return result


func _step_vertical(vertical: float, jump_pressed: bool, on_floor: bool, delta: float) -> float:
	_coyote_left = settings.coyote_time if on_floor else maxf(_coyote_left - delta, 0.0)
	if jump_pressed:
		_jump_buffer_left = settings.jump_buffer_time
	else:
		_jump_buffer_left = maxf(_jump_buffer_left - delta, 0.0)

	if _jump_buffer_left > 0.0 and (on_floor or _coyote_left > 0.0):
		_coyote_left = 0.0
		_jump_buffer_left = 0.0
		return settings.jump_velocity
	if on_floor:
		return vertical
	return vertical - settings.gravity * delta


func _horizontal_rate(direction: Vector2, on_floor: bool) -> float:
	var has_input: bool = not direction.is_zero_approx()
	if on_floor:
		return settings.ground_acceleration if has_input else settings.ground_deceleration
	return settings.air_acceleration if has_input else settings.air_deceleration
