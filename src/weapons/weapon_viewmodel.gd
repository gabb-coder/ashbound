class_name WeaponViewmodel
extends Node3D
## Moves the weapon model for feel. It bobs with the wielder's stride, trails
## behind their movement and turns, dips on a landing, kicks on a shot, drops
## for a reload, lowers for a sprint and comes up to the eye to aim.
##
## Driven by the wielder's MovementState and the weapon's handling, not by a
## clock of its own. Cosmetic only; where shots go is decided elsewhere.

@export var settings: ViewmodelSettings
## Where the eye looks along when aiming: the weapon's sight.
@export var aim_point: Node3D
## Where the trigger hand holds the weapon.
@export var grip_point: Node3D
## Where the supporting hand holds the weapon.
@export var support_point: Node3D

## What the wielder's body is doing. Set by the weapon; may be null.
var movement_state: MovementState
## How far a shot moves the model. Set by the weapon.
var recoil: RecoilPattern

var _rest: Transform3D
var _sway: Vector2 = Vector2.ZERO
var _kick: float = 0.0
## Which way the latest shot rolled the model: -1 left, 1 right.
var _kick_side: float = 0.0
var _bob_weight: float = 0.0
var _reload_weight: float = 0.0
var _reloading: bool = false
var _last_basis: Basis
var _aim: float = 0.0
var _previous_aim: float = 0.0
var _lowered: float = 0.0
var _previous_lowered: float = 0.0
var _lag_x: DampedSpring
var _lag_y: DampedSpring
var _lag_z: DampedSpring


func _ready() -> void:
	_rest = transform
	_last_basis = global_basis
	_lag_x = DampedSpring.new(settings.lag_frequency)
	_lag_y = DampedSpring.new(settings.lag_frequency)
	_lag_z = DampedSpring.new(settings.lag_frequency)


## A shot was fired. `weight` is how heavy it was next to the heaviest of the
## weapon's recoil pattern, and `side` the way it drifted.
func kick(weight: float = 1.0, side: float = 0.0) -> void:
	_kick = weight
	_kick_side = side


func set_reloading(reloading: bool) -> void:
	_reloading = reloading


## Sets how the weapon is held after a physics step: both are 0 to 1.
func set_pose(aim_amount: float, lowered_amount: float) -> void:
	_previous_aim = _aim
	_previous_lowered = _lowered
	_aim = aim_amount
	_lowered = lowered_amount


## The wielder touched down at `speed` m/s.
func land(speed: float) -> void:
	_lag_y.push(-speed * settings.landing_push_per_speed)


## How far the model is from rest, for checks: 0 when settled.
func get_kick() -> float:
	return _kick


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var holder: Node3D = get_parent_node_3d()
	var fraction: float = Engine.get_physics_interpolation_fraction()
	var aim: float = lerpf(_previous_aim, _aim, fraction)
	var lowered: float = lerpf(_previous_lowered, _lowered, fraction)
	var loose: float = lerpf(1.0, settings.aim_motion_scale, aim)

	_step_sway(holder, delta)
	_kick = lerpf(_kick, 0.0, _blend(recoil.model_recover_rate, delta))
	_reload_weight = lerpf(
		_reload_weight, 1.0 if _reloading else 0.0, _blend(settings.reload_blend_rate, delta)
	)
	var offset: Vector3 = (_bob(fraction, delta) + _lag(holder, delta)) * loose
	offset.y -= settings.reload_drop * _reload_weight
	offset.z += recoil.model_back * _kick * loose
	var tilt: Vector3 = Vector3(
		(_sway.y + deg_to_rad(recoil.model_up_degrees) * _kick) * loose
		- deg_to_rad(settings.reload_tilt_degrees) * _reload_weight,
		_sway.x * loose,
		(_sway.x * 0.5 - deg_to_rad(recoil.model_roll_degrees) * _kick * _kick_side) * loose,
	)
	transform = _held(holder, aim, lowered) * Transform3D(Basis.from_euler(tilt), offset)


## Where the weapon sits before the moving layers: at the hip, at the eye,
## or lowered, blended by `aim` and `lowered`.
func _held(holder: Node3D, aim: float, lowered: float) -> Transform3D:
	var held: Transform3D = _rest
	if aim_point != null and aim > 0.0:
		var eye_line: Vector3 = Vector3.FORWARD * settings.aim_eye_relief
		var at_eye: Vector3 = holder.transform.affine_inverse() * eye_line
		var aimed: Transform3D = Transform3D(
			_rest.basis, at_eye - _rest.basis * aim_point.position
		)
		held = held.interpolate_with(aimed, aim)
	if lowered > 0.0:
		var turn: Vector3 = settings.lowered_rotation_degrees * (PI / 180.0)
		var down: Transform3D = Transform3D(Basis.from_euler(turn), settings.lowered_offset)
		held = held.interpolate_with(held * down, lowered)
	return held


func _step_sway(holder: Node3D, delta: float) -> void:
	var turned: Vector3 = (_last_basis.inverse() * holder.global_basis).get_euler()
	_last_basis = holder.global_basis
	_sway = _sway.lerp(Vector2.ZERO, _blend(settings.sway_recover_rate, delta))
	_sway = (_sway + Vector2(turned.y, turned.x) * settings.sway_strength).limit_length(
		deg_to_rad(settings.sway_limit_degrees)
	)


## Stride bob, in metres. Follows the same stride as the camera, a little
## behind it.
func _bob(fraction: float, delta: float) -> Vector3:
	if movement_state == null:
		return Vector3.ZERO
	var striding: bool = (
		movement_state.on_floor
		and movement_state.stance != PlayerStance.Kind.SLIDE
		and movement_state.stance != PlayerStance.Kind.VAULT
	)
	_bob_weight = lerpf(
		_bob_weight, 1.0 if striding else 0.0, _blend(settings.bob_blend_rate, delta)
	)
	var strength: float = movement_state.get_horizontal_speed() * _bob_weight
	var phase: float = movement_state.stride_phase_at(fraction) - settings.bob_phase_lag
	return Vector3(
		StrideBob.lateral(phase) * settings.bob_side_per_speed * strength,
		StrideBob.vertical(phase) * settings.bob_height_per_speed * strength,
		0.0,
	)


## How far the weapon trails behind the body's movement, in metres.
func _lag(holder: Node3D, delta: float) -> Vector3:
	var target: Vector3 = Vector3.ZERO
	if movement_state != null:
		var local_velocity: Vector3 = holder.global_basis.inverse() * movement_state.velocity
		var limit: Vector3 = Vector3.ONE * settings.lag_limit
		target = (-local_velocity * settings.lag_per_speed).clamp(-limit, limit)
	return Vector3(
		_lag_x.step(delta, target.x), _lag_y.step(delta, target.y), _lag_z.step(delta, target.z)
	)


## Frame-rate independent blend factor for easing toward a target.
func _blend(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)
