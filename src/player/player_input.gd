class_name PlayerInput
extends Node
## Samples the local player's input. Inactive instances report no input, so
## remote players' copies of this node never read this machine's devices.

## Radians of rotation per pixel of mouse travel.
@export var mouse_sensitivity: float = 0.0025

var _active: bool = false
## Whether the mouse is held for looking and shooting. Esc lets go of it and
## a click takes it back.
var _mouse_captured: bool = false
## Set by the click that recaptures the mouse so it does not also fire.
var _fire_blocked: bool = false
var _look_delta: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_process_unhandled_input(_active)


func _exit_tree() -> void:
	if _active:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func set_active(active: bool) -> void:
	_active = active
	_look_delta = Vector2.ZERO
	set_process_unhandled_input(active)
	if active:
		_set_mouse_captured(true)


func is_active() -> bool:
	return _active


## X is strafe (right positive), Y is forward/back (forward negative).
func get_move_vector() -> Vector2:
	if not _active:
		return Vector2.ZERO
	return Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")


## Sprint only applies while moving forward.
func wants_sprint() -> bool:
	return _active and Input.is_action_pressed(&"sprint") and get_move_vector().y < 0.0


func is_jump_just_pressed() -> bool:
	return _active and Input.is_action_just_pressed(&"jump")


func is_fire_held() -> bool:
	return _can_fire() and Input.is_action_pressed(&"fire")


func is_fire_just_pressed() -> bool:
	return _can_fire() and Input.is_action_just_pressed(&"fire")


func is_reload_just_pressed() -> bool:
	return _active and Input.is_action_just_pressed(&"reload")


## Look rotation in radians gathered since the last call: X is yaw to the
## right, Y is pitch downward.
func consume_look() -> Vector2:
	var look: Vector2 = _look_delta
	_look_delta = Vector2.ZERO
	return look


func _can_fire() -> bool:
	if not Input.is_action_pressed(&"fire"):
		_fire_blocked = false
	return _active and _mouse_captured and not _fire_blocked


func _set_mouse_captured(captured: bool) -> void:
	_mouse_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _mouse_captured:
			var motion: InputEventMouseMotion = event
			_look_delta += motion.relative * mouse_sensitivity
	elif event.is_action_pressed(&"ui_cancel"):
		_set_mouse_captured(false)
	elif event is InputEventMouseButton and event.is_pressed() and not _mouse_captured:
		_set_mouse_captured(true)
		_fire_blocked = true
		get_viewport().set_input_as_handled()
