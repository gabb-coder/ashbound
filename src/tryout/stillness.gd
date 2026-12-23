class_name Stillness
extends RefCounted
## Whether the player is letting it happen: how long they have stood still
## without aiming or firing, and whether they have just scared the fetcher
## off by running or shooting. Looking round is not moving.
##
## Pure: holds no scene references.

var settings: HaulSettings
## Seconds they have stood still.
var held_for: float = 0.0
## A shot has gone off since the last step.
var _shot: bool = false
var _scared: bool = false


func _init(haul_settings: HaulSettings) -> void:
	settings = haul_settings


func hear_shot() -> void:
	_shot = true


## `speed` is the player's own, m/s; `aim_amount` 0 to 1. Whoever hops on the
## spot, off the ground, does not stand still.
func step(speed: float, aim_amount: float, on_ground: bool, delta: float) -> void:
	_scared = _shot or speed >= settings.running_speed
	var moves: bool = (
		not on_ground or speed > settings.still_speed or aim_amount > settings.aiming_from
	)
	held_for = 0.0 if moves or _scared else held_for + delta
	_shot = false


## They ran or shot in the last step.
func scares() -> bool:
	return _scared


func is_still() -> bool:
	return held_for > 0.0


## Still for long enough to be taken.
func is_willing() -> bool:
	return held_for >= settings.still_seconds


func reset() -> void:
	held_for = 0.0
	_shot = false
	_scared = false
