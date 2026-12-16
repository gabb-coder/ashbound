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
@onready var _weapon: Weapon = $Head/Camera3D/Weapon
@onready var _input: PlayerInput = $PlayerInput


func _ready() -> void:
	_motor = PlayerMotor.new(movement_settings)
	var is_local: bool = is_multiplayer_authority()
	_camera.current = is_local
	_input.set_active(is_local)
	set_process(is_local)
	set_physics_process(is_local)
	if is_local:
		_weapon.ammo_changed.connect(_on_weapon_ammo_changed)
		_weapon.reload_changed.connect(_on_weapon_reload_changed)
		_weapon.fired.connect(_on_weapon_fired)
		_announce_ammo.call_deferred()


func _process(delta: float) -> void:
	apply_look(_input.consume_look() + _weapon.step_recoil(delta))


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
	_update_weapon()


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


func _update_weapon() -> void:
	if _input.is_reload_just_pressed():
		_weapon.start_reload()
	var wants_fire: bool = (
		_input.is_fire_held() if _weapon.data.automatic else _input.is_fire_just_pressed()
	)
	if wants_fire:
		_weapon.try_fire(_camera.global_position, -_camera.global_basis.z, [get_rid()])


func _announce_ammo() -> void:
	EventBus.local_ammo_changed.emit(_weapon.ammo_in_magazine, _weapon.ammo_in_reserve)


## This peer saw its shot land on a hitbox, so it asks the host to confirm.
func _on_weapon_fired(shot: HitscanResult) -> void:
	var hitbox: Hitbox = shot.collider as Hitbox
	if hitbox != null:
		Combat.claim_hit(hitbox, shot, _weapon.data)


func _on_weapon_ammo_changed(in_magazine: int, in_reserve: int) -> void:
	EventBus.local_ammo_changed.emit(in_magazine, in_reserve)


func _on_weapon_reload_changed(is_reloading: bool) -> void:
	EventBus.local_reload_changed.emit(is_reloading)
