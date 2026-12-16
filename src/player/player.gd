class_name Player
extends CharacterBody3D
## First-person player body. The peer with multiplayer authority over this
## node drives it from local input; on every other peer it stays inert until
## movement sync feeds it.

@export var movement_settings: PlayerMovementSettings
@export_range(0.0, 90.0, 0.1, "degrees") var max_pitch_degrees: float = 89.0

var _motor: PlayerMotor

@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _input: PlayerInput = $PlayerInput


func _ready() -> void:
	_motor = PlayerMotor.new(movement_settings)
	var is_local: bool = is_multiplayer_authority()
	_camera.current = is_local
	_input.set_active(is_local)
	set_process(is_local)
	set_physics_process(is_local)


func _process(_delta: float) -> void:
	apply_look(_input.consume_look())


func _physics_process(delta: float) -> void:
	var move: Vector2 = _input.get_move_vector()
	var wish_direction: Vector3 = global_basis * Vector3(move.x, 0.0, move.y)
	velocity = _motor.step(
		velocity,
		wish_direction,
		_input.wants_sprint(),
		_input.is_jump_just_pressed(),
		is_on_floor(),
		delta,
	)
	move_and_slide()
	WorldOrigin.update_origin(global_position)


## Turns the body (yaw) and tilts the head (pitch). `look` is in radians:
## X is yaw to the right, Y is pitch downward.
func apply_look(look: Vector2) -> void:
	rotate_y(-look.x)
	var max_pitch: float = deg_to_rad(max_pitch_degrees)
	_head.rotation.x = clampf(_head.rotation.x - look.y, -max_pitch, max_pitch)


func get_pitch() -> float:
	return _head.rotation.x


## Canonical position, the same on every peer. Use this for anything sent
## over the network.
func get_world_position() -> Vector3:
	return WorldOrigin.to_world(global_position)
