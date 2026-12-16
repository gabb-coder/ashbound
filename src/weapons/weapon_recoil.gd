class_name WeaponRecoil
extends RefCounted
## Spreads each shot's kick over a few frames and then lets the view settle
## part of the way back. Works in look units: radians, X is yaw to the right,
## Y is pitch downward.

var _data: WeaponData
## Kick still to be applied to the view.
var _pending: Vector2 = Vector2.ZERO
## Applied kick that the view has yet to settle back from.
var _to_recover: Vector2 = Vector2.ZERO


func _init(data: WeaponData) -> void:
	_data = data


func add_kick(rng: RandomNumberGenerator) -> void:
	var yaw: float = rng.randf_range(-_data.recoil_yaw_degrees, _data.recoil_yaw_degrees)
	_pending += Vector2(deg_to_rad(yaw), -deg_to_rad(_data.recoil_pitch_degrees))


## Returns the look rotation to apply this frame.
func step(delta: float) -> Vector2:
	var remaining: Vector2 = _pending.move_toward(
		Vector2.ZERO, deg_to_rad(_data.recoil_snap_speed) * delta
	)
	var look: Vector2 = _pending - remaining
	_pending = remaining
	_to_recover += look * _data.recoil_recovery
	if not _pending.is_zero_approx():
		return look

	var unrecovered: Vector2 = _to_recover.move_toward(
		Vector2.ZERO, deg_to_rad(_data.recoil_recovery_speed) * delta
	)
	look -= _to_recover - unrecovered
	_to_recover = unrecovered
	return look
