class_name Player
extends CharacterBody3D
## First-person player body. The peer with multiplayer authority over this
## node drives it from local input; on every other peer it follows the state
## that peer sends.

const MILLISECONDS_PER_SECOND: float = 1000.0

@export var movement_settings: PlayerMovementSettings
@export_range(0.0, 90.0, 0.1, "degrees") var max_pitch_degrees: float = 89.0
## How far in the past other peers' players are shown, in seconds. Enough to
## always have a newer update to blend towards at the normal send rate.
@export var remote_interpolation_delay: float = 0.1

var _is_local: bool = false
var _motor: PlayerMotor
var _motor_input: MotorInput = MotorInput.new()
var _ground: GroundFollower
var _remote_state: SnapshotInterpolator = SnapshotInterpolator.new()

@onready var _collider: CollisionShape3D = $CollisionShape3D
@onready var _body_mesh: Node3D = $Body
@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _weapon: Weapon = $Head/Camera3D/Weapon
@onready var _input: PlayerInput = $PlayerInput


func _ready() -> void:
	_motor = PlayerMotor.new(movement_settings)
	_ground = GroundFollower.new(movement_settings)
	_is_local = is_multiplayer_authority()
	_camera.current = _is_local
	_body_mesh.visible = not _is_local
	_input.set_active(_is_local)
	set_physics_process(_is_local)
	if _is_local:
		_weapon.ammo_changed.connect(_on_weapon_ammo_changed)
		_weapon.reload_changed.connect(_on_weapon_reload_changed)
		_weapon.fired.connect(_on_weapon_fired)
		_announce_ammo.call_deferred()


func _exit_tree() -> void:
	GameState.clear_player_position(get_multiplayer_authority())


func _process(delta: float) -> void:
	if _is_local:
		apply_look(_input.consume_look() + _weapon.step_recoil(delta))
	else:
		_follow_remote_state()


func _physics_process(delta: float) -> void:
	_read_motor_input()
	velocity = _motor.step(velocity, _motor_input, delta)
	_ground.move(self, delta)
	_apply_stance()
	WorldOrigin.update_origin(global_position)
	GameState.set_player_position(get_multiplayer_authority(), get_world_position())
	_update_weapon()


## Turns the body (yaw) and tilts the head (pitch). `look` is in radians:
## X is yaw to the right, Y is pitch downward.
func apply_look(look: Vector2) -> void:
	rotate_y(-look.x)
	var max_pitch: float = deg_to_rad(max_pitch_degrees)
	_head.rotation.x = clampf(_head.rotation.x - look.y, -max_pitch, max_pitch)


func get_pitch() -> float:
	return _head.rotation.x


func get_yaw() -> float:
	return rotation.y


## Where the eyes are, in local space. Shots start here; cosmetic camera
## motion never moves it.
func get_eye_position() -> Vector3:
	return global_position + Vector3.UP * _motor.stance.get_eye_height()


## What the body did on the latest physics step.
func get_movement_state() -> MovementState:
	return _motor.state


## True when the body is standing on something. Unlike `is_on_floor`, this
## also holds while it steps over a ledge or follows a slope down.
func is_grounded() -> bool:
	return _ground.grounded


## Whether this peer controls this player.
func is_local() -> bool:
	return _is_local


## Records state received from the peer that owns this player. `time` is when
## it arrived, in seconds; `world_position` is canonical.
func push_remote_state(time: float, world_position: Vector3, yaw: float, pitch: float) -> void:
	_remote_state.push(time, world_position, yaw, pitch)
	GameState.set_player_position(get_multiplayer_authority(), world_position)


func get_weapon_data() -> WeaponData:
	return _weapon.data


## Draws a shot the peer that owns this player reported. `end_world_position`
## is canonical.
func show_remote_shot(end_world_position: Vector3, did_hit: bool) -> void:
	_weapon.show_shot(WorldOrigin.to_local(end_world_position), did_hit)


## Canonical position, the same on every peer. Use this for anything sent
## over the network.
func get_world_position() -> Vector3:
	return WorldOrigin.to_world(global_position)


func _follow_remote_state() -> void:
	var now: float = Time.get_ticks_msec() / MILLISECONDS_PER_SECOND
	if not _remote_state.sample(now - remote_interpolation_delay):
		return
	global_position = WorldOrigin.to_local(_remote_state.position)
	rotation.y = _remote_state.yaw
	_head.rotation.x = _remote_state.pitch


func _read_motor_input() -> void:
	var move: Vector2 = _input.get_move_vector()
	_motor_input.wish_direction = global_basis * Vector3(move.x, 0.0, move.y)
	_motor_input.facing = -global_basis.z
	_motor_input.wants_sprint = _input.wants_sprint()
	_motor_input.wants_crouch = _input.wants_crouch()
	_motor_input.jump_pressed = _input.is_jump_just_pressed()
	_motor_input.on_floor = _ground.grounded
	_motor_input.floor_normal = _ground.floor_normal
	_motor_input.can_stand = _can_stand()


## False when something overhead leaves no room for the standing collider.
func _can_stand() -> bool:
	var headroom: float = movement_settings.stand_height - _motor.stance.get_height()
	if headroom <= 0.0:
		return true
	return not test_move(global_transform, Vector3.UP * headroom)


## Fits the collider and the eyes to the current posture. The feet stay
## where they are.
func _apply_stance() -> void:
	var height: float = _motor.stance.get_height()
	var capsule: CapsuleShape3D = _collider.shape
	capsule.height = height
	_collider.position.y = height / 2.0
	_head.position.y = _motor.stance.get_eye_height()


func _update_weapon() -> void:
	if _input.is_reload_just_pressed():
		_weapon.start_reload()
	var wants_fire: bool = (
		_input.is_fire_held() if _weapon.data.automatic else _input.is_fire_just_pressed()
	)
	if wants_fire:
		_weapon.try_fire(get_eye_position(), -_head.global_basis.z, [get_rid()])


func _announce_ammo() -> void:
	var data: WeaponData = _weapon.data
	EventBus.local_weapon_changed.emit(data.display_name, data.magazine_size, data.reload_seconds)
	EventBus.local_ammo_changed.emit(_weapon.ammo_in_magazine, _weapon.ammo_in_reserve)


## Other peers are told where the shot went. If this peer saw it land on a
## hitbox, it also asks the host to confirm the hit.
func _on_weapon_fired(shot: HitscanResult) -> void:
	EventBus.local_shot_fired.emit(WorldOrigin.to_world(shot.end_position), shot.did_hit)
	var hitbox: Hitbox = shot.collider as Hitbox
	if hitbox != null:
		Combat.claim_hit(hitbox, shot, _weapon.data)


func _on_weapon_ammo_changed(in_magazine: int, in_reserve: int) -> void:
	EventBus.local_ammo_changed.emit(in_magazine, in_reserve)


func _on_weapon_reload_changed(is_reloading: bool) -> void:
	EventBus.local_reload_changed.emit(is_reloading)
