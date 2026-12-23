class_name Ammunition
extends RefCounted
## The rounds one weapon has, in its magazine and in reserve, and the reload
## that moves them from one to the other. Holds no reference to the scene.

## Times at or below this count as elapsed, so rounding never costs a frame.
const TIME_EPSILON: float = 0.00001

var in_magazine: int
var in_reserve: int

var _data: WeaponData
## Seconds left of the reload under way.
var _reload_left: float = 0.0


## Starts with as much as the weapon holds.
func _init(data: WeaponData) -> void:
	_data = data
	in_magazine = data.magazine_size
	in_reserve = data.reserve_ammo


func is_reloading() -> bool:
	return _reload_left > TIME_EPSILON


## Returns false when already reloading, the magazine is full, or there is
## nothing in reserve.
func start_reload() -> bool:
	if is_reloading() or in_magazine >= _data.magazine_size or in_reserve <= 0:
		return false
	_reload_left = _data.reload_seconds
	return true


## Ends a reload under way with nothing moved. Returns whether there was one.
func cancel_reload() -> bool:
	var was_reloading: bool = is_reloading()
	_reload_left = 0.0
	return was_reloading


## As much as the weapon holds, in the magazine and in reserve. Never takes
## away from either. A reload under way has nothing left to do.
func refill() -> void:
	in_magazine = maxi(in_magazine, _data.magazine_size)
	in_reserve = maxi(in_reserve, _data.reserve_ammo)


## Moves a reload on by `delta` seconds. Returns true on the step it is done,
## which is when the rounds move.
func step(delta: float) -> bool:
	if not is_reloading():
		return false
	_reload_left -= delta
	if is_reloading():
		return false
	_reload_left = 0.0
	var moved: int = mini(_data.magazine_size - in_magazine, in_reserve)
	in_magazine += moved
	in_reserve -= moved
	return true
