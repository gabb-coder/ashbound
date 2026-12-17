class_name SpreadModel
extends RefCounted
## How accurate the next shot is: one answer from stance, movement, sustained
## fire and aiming. Shots scatter by it and the crosshair draws it, so what
## the player is shown is what the weapon does.

var _settings: SpreadSettings
## Spread built up by recent shots, degrees.
var _sustained: float = 0.0


func _init(settings: SpreadSettings) -> void:
	_settings = settings


## A shot was fired.
func add_shot() -> void:
	_sustained = minf(
		_sustained + _settings.per_shot_degrees, _settings.sustained_limit_degrees
	)


## Steadies the weapon over `delta` seconds without firing.
func update(delta: float) -> void:
	_sustained = move_toward(_sustained, 0.0, _settings.recovery_degrees_per_second * delta)


## Half-angle of the cone the next shot scatters within, degrees, for a
## wielder whose body is doing `state`.
func get_degrees(state: MovementState) -> float:
	var aim: float = state.aim_amount
	var held: float = lerpf(_settings.hip_degrees, _settings.aimed_degrees, aim)
	var speed: float = minf(state.get_horizontal_speed(), _settings.move_speed_limit)
	var moving: float = (
		speed * _settings.move_degrees_per_speed * lerpf(1.0, _settings.aimed_move_share, aim)
	)
	var firing: float = _sustained * lerpf(1.0, _settings.aimed_sustained_share, aim)
	var steadied: float = lerpf(1.0, _settings.crouch_scale, state.crouch_amount)
	var airborne: float = 0.0 if state.on_floor else _settings.airborne_degrees
	return (held + moving + firing) * steadied + airborne


## Spread built up by recent shots, degrees.
func get_sustained_degrees() -> float:
	return _sustained
