class_name Player
extends CharacterBody3D
## First-person player body. The peer with multiplayer authority over this
## node drives it from local input; on every other peer it follows the state
## that peer sends.

## Every player body is in this group, on every peer: what sees players
## (a monster's Perception) finds them through it.
const GROUP: StringName = &"players"

@export var movement_settings: PlayerMovementSettings
@export_range(0.0, 90.0, 0.1, "degrees") var max_pitch_degrees: float = 89.0
## How far in the past other peers' players are shown, in seconds. Enough to
## still have a newer update to blend towards when one of them is lost or
## late at the normal send rate.
@export var remote_interpolation_delay: float = 0.15
## Where the weapon is held relative to the eye on a player seen from
## outside, in metres: stock at the shoulder, not out where the first-person
## view puts it.
@export var remote_weapon_offset: Vector3 = Vector3(0.14, -0.2, -0.22)

var _is_local: bool = false
## Runs this peer's own player; null on other peers' players.
var _locomotion: PlayerLocomotion
## Runs another peer's player; null on this peer's own.
var _remote: PlayerRemote
## This player's health as the host reports it: input gate, posture, weapon,
## hurt, respawn and revive.
var _vitals: PlayerVitalsLink
var _aiming: bool = false
## Weapon pose last sent to the HUD: x is aim amount, y is lowered amount.
var _announced_view: Vector2 = Vector2.ZERO
## Shot spread last sent to the HUD, degrees.
var _announced_spread: float = -1.0

@onready var _collider: CollisionShape3D = $CollisionShape3D
@onready var _figure: PlayerFigure = $Body
@onready var _head: CameraRig = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _weapon: Weapon = $Head/Camera3D/Weapon
@onready var _input: PlayerInput = $PlayerInput
@onready var _foley: PlayerFoley = $Foley


func _ready() -> void:
	add_to_group(GROUP)
	_is_local = is_multiplayer_authority()
	_camera.current = _is_local
	_input.set_active(_is_local)
	set_physics_process(_is_local)
	if _is_local:
		_locomotion = PlayerLocomotion.new(self, _collider, _input, movement_settings)
		_figure.hide_and_stop()
		_weapon.ammo_changed.connect(_on_weapon_ammo_changed)
		_weapon.reload_changed.connect(_on_weapon_reload_changed)
		_weapon.fired.connect(_on_weapon_fired)
		_weapon.follow(_locomotion.get_state())
		_head.aim_zoom = _weapon.data.aim_zoom
		_head.activate(_locomotion.get_state())
		_announce_ammo.call_deferred()
	else:
		_weapon.position = remote_weapon_offset
		_remote = PlayerRemote.new(
			self, _collider, _head, _weapon, movement_settings, remote_interpolation_delay
		)
		_figure.follow(_remote.movement.state, _head, _weapon.get_grip_points())
		EventBus.player_hurt.connect(_on_remote_hurt)
	_vitals = PlayerVitalsLink.new(self, _input, _head, _locomotion, _remote)
	add_child(_vitals)


func _exit_tree() -> void:
	GameState.clear_player_position(get_multiplayer_authority())


func _process(delta: float) -> void:
	if _is_local:
		apply_look(_input.consume_look() + _weapon.step_recoil(delta))
	elif _remote.update(NetManager.local_time(), delta):
		_foley.step(_remote.movement.state, self)


func _physics_process(delta: float) -> void:
	var aim_held: bool = _input.is_aim_held()
	var wants_fire: bool = (
		_input.is_fire_held() if _weapon.data.automatic else _input.is_fire_just_pressed()
	)
	_locomotion.sprint_blocked = aim_held or wants_fire
	_locomotion.aim_amount = _weapon.get_aim_amount()
	_locomotion.tick(delta)
	_aiming = aim_held and not _locomotion.motor.is_vaulting() and _vitals.allows_weapon()
	_head.physics_update(global_position, _locomotion.get_eye_height(), delta)
	WorldOrigin.update_origin(global_position)
	GameState.set_player_position(get_multiplayer_authority(), get_world_position())
	_update_weapon(wants_fire, delta)
	_foley.step(_locomotion.get_state(), self)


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
	var stance: PlayerStance = _locomotion.motor.stance if _is_local else _remote.movement.stance
	return global_position + Vector3.UP * stance.get_eye_height()


## What the body did on its latest step: this peer's own player from its
## motor, another peer's from the updates it sends.
func get_movement_state() -> MovementState:
	return _locomotion.get_state() if _is_local else _remote.movement.state


## True when something holds the body up. Unlike `is_on_floor`, this also
## holds while it steps over a ledge, follows a slope down or slides down a
## face too steep to stand on.
func is_grounded() -> bool:
	return _locomotion.is_grounded() if _is_local else _remote.movement.state.on_floor


## What this peer's own player is doing, packed for sending: see
## PlayerStateFlags.
func get_state_flags() -> int:
	return PlayerStateFlags.pack(
		get_movement_state().stance, is_grounded(), _aiming, _weapon.is_reloading()
	)


## Whether this peer controls this player.
func is_local() -> bool:
	return _is_local


func get_vitals_link() -> PlayerVitalsLink:
	return _vitals


## Records state received from the peer that owns this player. `sent_at` is
## on that peer's clock and `arrived_at` on this one's, in seconds;
## `world_position` is canonical; `flags` are PlayerStateFlags.
func push_remote_state(
	sent_at: float, arrived_at: float, world_position: Vector3, yaw: float, pitch: float,
	flags: int,
) -> void:
	_remote.push(sent_at, arrived_at, world_position, yaw, pitch, flags)
	GameState.set_player_position(get_multiplayer_authority(), world_position)


## Puts this peer's own player at `world_position` (canonical, the feet), at
## rest, on ground that is there: a spawn, a respawn or a correction. The
## only way anything but its own movement moves it.
func place(world_position: Vector3) -> void:
	if ChunkManager.active != null:
		ChunkManager.active.require(world_position)
	_locomotion.teleport(WorldOrigin.to_local(world_position))
	GameState.set_player_position(get_multiplayer_authority(), world_position)


func get_weapon_data() -> WeaponData:
	return _weapon.data


## Flies a round the peer that owns this player reported, once this player
## is drawn at the moment it fired. `arrived_at` is this peer's clock.
func show_remote_shot(shot: Shot, arrived_at: float) -> void:
	_remote.queue_shot(shot, arrived_at)


## Canonical position, the same on every peer. Use this for anything sent
## over the network.
func get_world_position() -> Vector3:
	return WorldOrigin.to_world(global_position)


## Aiming and firing give way to running and climbing, and to being down or
## reviving someone: the weapon is lowered then, and has to come back up
## before it can fire.
func _update_weapon(wants_fire: bool, delta: float) -> void:
	var state: MovementState = _locomotion.get_state()
	var climbing: bool = state.stance == PlayerStance.Kind.VAULT
	var running: bool = state.stance == PlayerStance.Kind.SPRINT and state.sprint_share > 0.0
	var lowered: bool = climbing or running or not _vitals.allows_weapon()
	_weapon.update_handling(_aiming, lowered, state.landing_speed, delta)
	var view: Vector2 = Vector2(_weapon.get_aim_amount(), _weapon.get_lowered_amount())
	if view != _announced_view:
		_announced_view = view
		EventBus.local_view_changed.emit(view.x, view.y)
	var spread: float = _weapon.get_spread_degrees()
	if not is_equal_approx(spread, _announced_spread):
		_announced_spread = spread
		EventBus.local_spread_changed.emit(spread)
	if _input.is_reload_just_pressed():
		_weapon.start_reload()
	if wants_fire:
		_weapon.try_fire(get_eye_position(), -_head.global_basis.z, [get_rid()])


func _announce_ammo() -> void:
	var data: WeaponData = _weapon.data
	EventBus.local_weapon_changed.emit(data.display_name, data.magazine_size, data.reload_seconds)
	EventBus.local_ammo_changed.emit(_weapon.ammo_in_magazine, _weapon.ammo_in_reserve)


## The shot jolts the camera, and other peers are told of the round so that
## they can fly it too.
func _on_weapon_fired(shot: Shot) -> void:
	_head.add_shake(_weapon.get_last_shot_shake())
	EventBus.local_shot_fired.emit(shot.origin, shot.direction, shot.fire_time)


## Another peer's player is seen to rock away from a blow the host reports,
## harder the harder it lands; its owner feels it through the camera.
func _on_remote_hurt(
	peer_id: int, amount: float, source_position: Vector3, _kind: StringName
) -> void:
	if peer_id != get_multiplayer_authority():
		return
	var away: Vector3 = get_eye_position() - WorldOrigin.to_local(source_position)
	var strength: float = Combat.player_health.settings.hurt_share(amount)
	_figure.flinch(strength, _figure.global_basis.inverse() * away)


func _on_weapon_ammo_changed(in_magazine: int, in_reserve: int) -> void:
	EventBus.local_ammo_changed.emit(in_magazine, in_reserve)


func _on_weapon_reload_changed(is_reloading: bool) -> void:
	EventBus.local_reload_changed.emit(is_reloading)
