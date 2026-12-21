class_name PlayerInput
extends Node
## Samples the local player's input. Inactive instances report no input, so
## remote players' copies of this node never read this machine's devices.
##
## An active instance holds the mouse for looking. While a menu is open
## (GameState.menu_open) it lets the mouse go and reports no input either.
##
## `condition` gates what the player may do, as the host decides it: a
## downed player can only look and crawl, a dead one only look. Physics keeps
## running behind the gate, as it does behind the menu.

## Radians of rotation per pixel of mouse travel, measured on the screen so
## it does not change with the size of the window.
@export var mouse_sensitivity: float = 0.0025

## The player's condition as the host last reported it. Set by the owner
## (PlayerVitalsLink).
var condition: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
var _active: bool = false
## Set when a menu closes so the click that closed it does not also fire.
var _fire_blocked: bool = false
var _look_delta: Vector2 = Vector2.ZERO


func _ready() -> void:
	EventBus.menu_visibility_changed.connect(_on_menu_visibility_changed)
	set_process_unhandled_input(_active)


func _exit_tree() -> void:
	if _active:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func set_active(active: bool) -> void:
	_active = active
	_look_delta = Vector2.ZERO
	set_process_unhandled_input(active)
	if active:
		_apply_mouse_mode()


func is_active() -> bool:
	return _active


## X is strafe (right positive), Y is forward/back (forward negative).
func get_move_vector() -> Vector2:
	if not _has_focus() or condition == PlayerCondition.Kind.DEAD:
		return Vector2.ZERO
	return Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")


## Sprint only applies while moving forward.
func wants_sprint() -> bool:
	return _can_act() and Input.is_action_pressed(&"sprint") and get_move_vector().y < 0.0


func wants_crouch() -> bool:
	return _can_act() and Input.is_action_pressed(&"crouch")


func is_jump_just_pressed() -> bool:
	return _can_act() and Input.is_action_just_pressed(&"jump")


func is_fire_held() -> bool:
	return _can_fire() and Input.is_action_pressed(&"fire")


func is_fire_just_pressed() -> bool:
	return _can_fire() and Input.is_action_just_pressed(&"fire")


func is_aim_held() -> bool:
	return _can_act() and Input.is_action_pressed(&"aim")


func is_reload_just_pressed() -> bool:
	return _can_act() and Input.is_action_just_pressed(&"reload")


## True while the interact key is held by a player who is up: reviving a
## downed teammate is held, not pressed.
func interact_held() -> bool:
	return _can_act() and Input.is_action_pressed(&"interact")


## Look rotation in radians gathered since the last call: X is yaw to the
## right, Y is pitch downward.
func consume_look() -> Vector2:
	var look: Vector2 = _look_delta
	_look_delta = Vector2.ZERO
	return look


## True when this instance reads this machine's input and no menu is open.
func _has_focus() -> bool:
	return _active and not GameState.menu_open


## True when this instance has focus and the player is up, so may do more
## than look and crawl.
func _can_act() -> bool:
	return _has_focus() and condition == PlayerCondition.Kind.ALIVE


func _can_fire() -> bool:
	if not Input.is_action_pressed(&"fire"):
		_fire_blocked = false
	return _can_act() and not _fire_blocked


func _apply_mouse_mode() -> void:
	Input.mouse_mode = (
		Input.MOUSE_MODE_VISIBLE if GameState.menu_open else Input.MOUSE_MODE_CAPTURED
	)


func _on_menu_visibility_changed(is_open: bool) -> void:
	if not _active:
		return
	_look_delta = Vector2.ZERO
	_fire_blocked = not is_open
	_apply_mouse_mode()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _has_focus():
		var motion: InputEventMouseMotion = event
		_look_delta += motion.screen_relative * mouse_sensitivity
