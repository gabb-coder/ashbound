class_name Weapon
extends Node3D
## A weapon: fire rate, magazine, reload, spread and recoil.
##
## The wielder decides when to fire and supplies the line of sight. Each shot
## is a round handed to the round simulator, which flies it; what it does to
## health is the host's decision.
##
## show_remote_shot() does the same for a shot another peer reports for this
## weapon, without using a round of this peer's ammunition.

## A round left the barrel. For telling other peers.
signal fired(shot: Shot)
signal ammo_changed(in_magazine: int, in_reserve: int)
signal reload_changed(is_reloading: bool)
## What the weapon was seen to do, whoever holds it: fire, click on empty
## with nothing to load, and start or stop being reloaded. For sound.
signal shot_shown(shot: Shot)
signal dry_fired
signal reload_shown(is_reloading: bool)

## Timers at or below this count as elapsed, so rounding never costs a frame.
const TIME_EPSILON: float = 0.00001

@export var data: WeaponData
## Drawn along the flight of each tracer round. Optional.
@export var tracer_scene: PackedScene
@export var muzzle_flash_seconds: float = 0.05

var ammo_in_magazine: int = 0
var ammo_in_reserve: int = 0

var _cooldown_left: float = 0.0
var _reload_left: float = 0.0
var _recoil: WeaponRecoil
var _handling: WeaponHandling
var _spread: SpreadModel
## What the wielder's body is doing; a body at rest until follow() is called.
var _wielder: MovementState = MovementState.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Rounds this weapon has sent off, for picking out the tracers.
var _rounds_launched: int = 0
## Whether the trigger was down on the last physics step, and on this one.
var _trigger_held: bool = false
var _trigger_seen: bool = false
var _shown_reloading: bool = false

@onready var _muzzle: Marker3D = $Viewmodel/Muzzle
@onready var _muzzle_flash: Node3D = $Viewmodel/Muzzle/Flash
@onready var _viewmodel: WeaponViewmodel = $Viewmodel
@onready var _flash_timer: Timer = $FlashTimer


func _ready() -> void:
	_muzzle_flash.visible = false
	_flash_timer.timeout.connect(_muzzle_flash.hide)
	_recoil = WeaponRecoil.new(data.recoil)
	_handling = WeaponHandling.new(data)
	_spread = SpreadModel.new(data.spread)
	_viewmodel.recoil = data.recoil
	ammo_in_magazine = data.magazine_size
	ammo_in_reserve = data.reserve_ammo


func _physics_process(delta: float) -> void:
	_tick_cooldown(delta)
	_spread.update(delta)
	_trigger_held = _trigger_seen
	_trigger_seen = false
	if is_reloading():
		_reload_left -= delta
		if not is_reloading():
			_finish_reload()


func is_reloading() -> bool:
	return _reload_left > TIME_EPSILON


func can_fire() -> bool:
	return (
		ammo_in_magazine > 0
		and _cooldown_left <= TIME_EPSILON
		and not is_reloading()
		and _handling.is_ready()
	)


## Tells the model what the wielder's body is doing, so it can move with it.
func follow(state: MovementState) -> void:
	_wielder = state
	_viewmodel.movement_state = state


## Advances how the weapon is held by one physics step: raised to aim, or
## lowered out of the way. `landing_speed` is non-zero on a touchdown.
func update_handling(
	wants_aim: bool, wants_lowered: bool, landing_speed: float, delta: float
) -> void:
	_handling.update(wants_aim, wants_lowered, delta)
	_viewmodel.set_pose(_handling.get_aim_amount(), _handling.get_lowered_amount())
	if landing_speed > 0.0:
		_viewmodel.land(landing_speed)


## Shows or ends the reload pose without touching the ammunition: all there
## is to a reload of a weapon whose wielder is another peer's player.
func show_reloading(reloading: bool) -> void:
	if reloading == _shown_reloading:
		return
	_shown_reloading = reloading
	_viewmodel.set_reloading(reloading)
	reload_shown.emit(reloading)


## Where the hands hold the weapon: the trigger hand, then the supporting
## hand.
func get_grip_points() -> Array[Node3D]:
	return [_viewmodel.grip_point, _viewmodel.support_point]


## 0 at the hip to 1 at the eye.
func get_aim_amount() -> float:
	return _handling.get_aim_amount()


## 0 ready to 1 lowered out of the way.
func get_lowered_amount() -> float:
	return _handling.get_lowered_amount()


## Half-angle of the cone the next shot scatters within, degrees.
func get_spread_degrees() -> float:
	return _spread.get_degrees(_wielder)


## Fires along the given line of sight if the weapon is ready. Pulling the
## trigger on an empty magazine starts a reload instead, or only clicks when
## there is nothing to load. Returns whether a round was fired. `origin` is
## in local (scene) space.
func try_fire(origin: Vector3, direction: Vector3, exclude: Array[RID] = []) -> bool:
	var fresh_pull: bool = not _trigger_held
	_trigger_held = true
	_trigger_seen = true
	if not can_fire():
		if ammo_in_magazine == 0 and not is_reloading() and not start_reload() and fresh_pull:
			dry_fired.emit()
		return false
	ammo_in_magazine -= 1
	_cooldown_left += data.seconds_per_shot()
	ammo_changed.emit(ammo_in_magazine, ammo_in_reserve)

	var aim: Vector3 = Hitscan.apply_spread(direction, get_spread_degrees(), _rng)
	var shot: Shot = Shot.create(
		WorldOrigin.to_world(origin),
		Ballistics.launch_direction(aim, data),
		NetManager.session_time(),
		data,
		get_multiplayer_authority(),
	)
	_spread.add_shot()
	_recoil.add_kick(_rng, _hold_scale())
	_show_firing(_recoil.get_last_weight(), _recoil.get_last_side())
	_launch(shot, exclude, true)
	fired.emit(shot)
	return true


## How hard the last shot fired jolts the wielder's camera, 0 to 1.
func get_last_shot_shake() -> float:
	return data.recoil.camera_shake * _recoil.get_last_weight()


## Draws and flies a shot another peer reported for this weapon.
func show_remote_shot(shot: Shot) -> void:
	_show_firing(1.0, 0.0)
	_launch(shot, [], false)


## Muzzle flash and the model's kick. Cosmetic.
func _show_firing(kick_weight: float, kick_side: float) -> void:
	_muzzle_flash.visible = true
	_muzzle_flash.rotation.z = _rng.randf_range(0.0, TAU)
	_flash_timer.start(muzzle_flash_seconds)
	_viewmodel.kick(kick_weight, kick_side)


## Hands the round to the simulator. A tracer round takes a streak with it,
## which starts at the muzzle and joins the round's path from the eye.
func _launch(shot: Shot, exclude: Array[RID], owned: bool) -> void:
	var tracer: Tracer = null
	var is_tracer: bool = data.tracer_every > 0 and _rounds_launched % data.tracer_every == 0
	_rounds_launched += 1
	if is_tracer and tracer_scene != null:
		tracer = tracer_scene.instantiate()
		get_tree().root.add_child(tracer)
		tracer.start(_muzzle.global_position)
	var muzzle_offset: Vector3 = _muzzle.global_position - WorldOrigin.to_local(shot.origin)
	Combat.rounds.launch(shot, exclude, owned, tracer, muzzle_offset)
	shot_shown.emit(shot)


func is_showing_muzzle_flash() -> bool:
	return _muzzle_flash.visible


## Returns false when already reloading, the magazine is full, or there is no
## reserve ammo.
func start_reload() -> bool:
	if is_reloading() or ammo_in_magazine >= data.magazine_size or ammo_in_reserve <= 0:
		return false
	_reload_left = data.reload_seconds
	show_reloading(true)
	reload_changed.emit(true)
	return true


## Look rotation from recoil to apply to the wielder's view this frame.
func step_recoil(delta: float) -> Vector2:
	return _recoil.step(delta)


## Share of the recoil the wielder's hold lets through: less with the sights
## at the eye, and less crouched.
func _hold_scale() -> float:
	var pattern: RecoilPattern = data.recoil
	return (
		lerpf(1.0, pattern.aimed_scale, _wielder.aim_amount)
		* lerpf(1.0, pattern.crouch_scale, _wielder.crouch_amount)
	)


## Counts the cooldown down, letting it run slightly negative on the frame it
## elapses: try_fire() adds the next interval to that remainder, so sustained
## fire keeps the weapon's true rate. An unused remainder is dropped.
func _tick_cooldown(delta: float) -> void:
	if _cooldown_left <= 0.0:
		_cooldown_left = 0.0
	else:
		_cooldown_left -= delta


func _finish_reload() -> void:
	_reload_left = 0.0
	var moved: int = mini(data.magazine_size - ammo_in_magazine, ammo_in_reserve)
	ammo_in_magazine += moved
	ammo_in_reserve -= moved
	ammo_changed.emit(ammo_in_magazine, ammo_in_reserve)
	show_reloading(false)
	reload_changed.emit(false)

