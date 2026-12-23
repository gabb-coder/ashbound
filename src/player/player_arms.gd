class_name PlayerArms
extends RefCounted
## Runs the weapon of this peer's own player for a physics step: aims,
## lowers, reloads and fires it as the player's input and what the body is
## doing allow, and tells the HUD how it is held, how accurate it is and
## what is in it.

## True while the player's hands are at something else or hold it: the
## weapon can be neither aimed, fired nor loaded, and a reload is broken off.
var hands_full: bool = false

var _weapon: Weapon
var _input: PlayerInput
var _head: CameraRig
var _body: CollisionObject3D
var _aim_held: bool = false
var _wants_fire: bool = false
var _aiming: bool = false
## Weapon pose last sent to the HUD: x is aim amount, y is lowered amount.
var _announced_view: Vector2 = Vector2.ZERO
## Shot spread last sent to the HUD, degrees.
var _announced_spread: float = -1.0


func _init(weapon: Weapon, input: PlayerInput, head: CameraRig, body: CollisionObject3D) -> void:
	_weapon = weapon
	_input = input
	_head = head
	_body = body
	_weapon.ammo_changed.connect(_on_weapon_ammo_changed)
	_weapon.reload_changed.connect(_on_weapon_reload_changed)
	_weapon.fired.connect(_on_weapon_fired)
	_announce_ammo.call_deferred()


## Reads what the player asks of the weapon on this step. Before the body
## moves, which it bears on (`blocks_sprint`).
func read_input() -> void:
	_aim_held = _input.is_aim_held() and not hands_full
	_wants_fire = (
		_input.is_fire_held() if _weapon.data.automatic else _input.is_fire_just_pressed()
	) and not hands_full


func blocks_sprint() -> bool:
	return _aim_held or _wants_fire


## Whether the player aims, or would if the weapon were up.
func is_aiming() -> bool:
	return _aiming


## Advances by one physics step, once the body has moved: `state` is what it
## did and `eye` where its eyes are, in local space. Aiming and firing give
## way to running and climbing, and to whatever else rules the weapon out
## (`allowed`): it is lowered then, and has to come back up before it can
## fire.
func tick(state: MovementState, eye: Vector3, allowed: bool, delta: float) -> void:
	allowed = allowed and not hands_full
	var climbing: bool = state.stance == PlayerStance.Kind.VAULT
	var running: bool = state.stance == PlayerStance.Kind.SPRINT and state.sprint_share > 0.0
	_aiming = _aim_held and not climbing and allowed
	var lowered: bool = climbing or running or not allowed
	_weapon.update_handling(_aiming, lowered, state.landing_speed, delta)
	_announce_hold()
	if hands_full:
		_weapon.cancel_reload()
	elif _input.is_reload_just_pressed():
		_weapon.start_reload()
	if _wants_fire:
		_weapon.try_fire(eye, -_head.global_basis.z, [_body.get_rid()])


func _announce_hold() -> void:
	var view: Vector2 = Vector2(_weapon.get_aim_amount(), _weapon.get_lowered_amount())
	if view != _announced_view:
		_announced_view = view
		EventBus.local_view_changed.emit(view.x, view.y)
	var spread: float = _weapon.get_spread_degrees()
	if not is_equal_approx(spread, _announced_spread):
		_announced_spread = spread
		EventBus.local_spread_changed.emit(spread)


func _announce_ammo() -> void:
	var data: WeaponData = _weapon.data
	EventBus.local_weapon_changed.emit(data.display_name, data.magazine_size, data.reload_seconds)
	EventBus.local_ammo_changed.emit(_weapon.ammo_in_magazine, _weapon.ammo_in_reserve)


## The shot jolts the camera, and other peers are told of the round so that
## they can fly it too.
func _on_weapon_fired(shot: Shot) -> void:
	_head.add_shake(_weapon.get_last_shot_shake())
	EventBus.local_shot_fired.emit(shot.origin, shot.direction, shot.fire_time)


func _on_weapon_ammo_changed(in_magazine: int, in_reserve: int) -> void:
	EventBus.local_ammo_changed.emit(in_magazine, in_reserve)


func _on_weapon_reload_changed(is_reloading: bool) -> void:
	EventBus.local_reload_changed.emit(is_reloading)
