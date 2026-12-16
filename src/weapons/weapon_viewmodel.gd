class_name WeaponViewmodel
extends Node3D
## Moves the weapon model for feel: it lags behind turns, bobs while its
## wielder moves, kicks back on a shot and dips during a reload. Cosmetic
## only; where shots go is decided elsewhere.

@export_group("Sway")
## How far the model lags, per radian the view turned this frame.
@export var sway_strength: float = 0.55
@export var sway_limit_degrees: float = 4.0
@export var sway_recover_rate: float = 9.0

@export_group("Bob")
@export var bob_height: float = 0.012
@export var bob_side: float = 0.008
@export var bob_frequency: float = 11.0
## Horizontal speed at which the bob is at full strength.
@export var bob_full_speed: float = 5.0
@export var bob_blend_rate: float = 8.0

@export_group("Kick")
@export var kick_back: float = 0.05
@export var kick_up_degrees: float = 3.0
@export var kick_recover_rate: float = 16.0

@export_group("Reload")
@export var reload_drop: float = 0.12
@export var reload_tilt_degrees: float = 32.0
@export var reload_blend_rate: float = 9.0

var _rest: Transform3D
var _sway: Vector2 = Vector2.ZERO
var _kick: float = 0.0
var _bob_phase: float = 0.0
var _bob_weight: float = 0.0
var _reload_weight: float = 0.0
var _reloading: bool = false
var _last_basis: Basis
var _last_position: Vector3


func _ready() -> void:
	_rest = transform
	_last_basis = global_basis
	_last_position = global_position


func kick() -> void:
	_kick = 1.0


func set_reloading(reloading: bool) -> void:
	_reloading = reloading


## How far the model is from rest, for checks: 0 when settled.
func get_kick() -> float:
	return _kick


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var holder: Node3D = get_parent_node_3d()
	var turned: Vector3 = (_last_basis.inverse() * holder.global_basis).get_euler()
	_last_basis = holder.global_basis
	_sway = _sway.lerp(Vector2.ZERO, _blend(sway_recover_rate, delta))
	_sway = (_sway + Vector2(turned.y, turned.x) * sway_strength).limit_length(
		deg_to_rad(sway_limit_degrees)
	)

	var moved: Vector3 = (holder.global_position - _last_position) / delta
	_last_position = holder.global_position
	var pace: float = clampf(Vector2(moved.x, moved.z).length() / bob_full_speed, 0.0, 1.0)
	_bob_weight = lerpf(_bob_weight, pace, _blend(bob_blend_rate, delta))
	_bob_phase = fmod(_bob_phase + delta * bob_frequency, TAU)

	_kick = lerpf(_kick, 0.0, _blend(kick_recover_rate, delta))
	_reload_weight = lerpf(
		_reload_weight, 1.0 if _reloading else 0.0, _blend(reload_blend_rate, delta)
	)

	var offset: Vector3 = Vector3(
		cos(_bob_phase) * bob_side * _bob_weight,
		-absf(sin(_bob_phase)) * bob_height * _bob_weight - reload_drop * _reload_weight,
		kick_back * _kick,
	)
	var tilt: Vector3 = Vector3(
		_sway.y + deg_to_rad(kick_up_degrees) * _kick - deg_to_rad(reload_tilt_degrees) * _reload_weight,
		_sway.x,
		_sway.x * 0.5,
	)
	transform = _rest * Transform3D(Basis.from_euler(tilt), offset)


## Frame-rate independent blend factor for easing toward a target.
func _blend(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)
