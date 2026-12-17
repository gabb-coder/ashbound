class_name WeaponRecoil
extends RefCounted
## Plays a weapon's recoil pattern on the wielder's aim: each shot's kick is
## spread over a few frames, then the aim settles part of the way back.
## Works in look units: radians, X is yaw to the right, Y is pitch downward.

var _pattern: RecoilPattern
## Kick still to be applied to the view.
var _pending: Vector2 = Vector2.ZERO
## Applied kick that the view has yet to settle back from.
var _to_recover: Vector2 = Vector2.ZERO
## Shots fired in the burst so far.
var _shots: int = 0
var _since_shot: float = 0.0
## How heavy the latest shot was, 0 to 1, and which way it drifted.
var _last_weight: float = 0.0
var _last_side: float = 0.0


func _init(pattern: RecoilPattern) -> void:
	_pattern = pattern


## A shot was fired. `scale` is the share of the kick the wielder's hold lets
## through. Chance varies the size of the authored kick, never its shape.
func add_kick(rng: RandomNumberGenerator, scale: float = 1.0) -> void:
	var kick: Vector2 = _pattern.kick_of(_shots)
	var varied: float = 1.0 + rng.randf_range(-_pattern.variation, _pattern.variation)
	_pending += Vector2(deg_to_rad(kick.x), -deg_to_rad(kick.y)) * (varied * scale)
	_last_weight = _pattern.weight_of(_shots) * varied
	_last_side = signf(kick.x)
	_shots += 1
	_since_shot = 0.0


## Returns the look rotation to apply this frame.
func step(delta: float) -> Vector2:
	_since_shot += delta
	if _since_shot >= _pattern.reset_seconds:
		_shots = 0
	var remaining: Vector2 = _pending.move_toward(
		Vector2.ZERO, deg_to_rad(_pattern.kick_speed) * delta
	)
	var look: Vector2 = _pending - remaining
	_pending = remaining
	_to_recover += look * _pattern.recovery
	if not _pending.is_zero_approx():
		return look

	var unrecovered: Vector2 = _to_recover.move_toward(
		Vector2.ZERO, deg_to_rad(_pattern.recovery_speed) * delta
	)
	look -= _to_recover - unrecovered
	_to_recover = unrecovered
	return look


## Shots fired in the burst so far.
func get_burst_length() -> int:
	return _shots


## How heavy the latest shot was next to the heaviest of the pattern.
func get_last_weight() -> float:
	return _last_weight


## Which way the latest shot drifted: -1 left, 1 right, 0 neither.
func get_last_side() -> float:
	return _last_side
