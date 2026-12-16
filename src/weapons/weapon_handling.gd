class_name WeaponHandling
extends RefCounted
## How the weapon is being held: how far it is raised to the eye, and how far
## it is lowered out of the way while sprinting or climbing. Both take time,
## and a lowered weapon cannot fire until it is back up.
##
## Holds no reference to the scene.

var _data: WeaponData
## 0 at the hip to 1 at the eye, moving at a constant rate.
var _aim_progress: float = 0.0
## 0 ready to 1 fully lowered, moving at a constant rate.
var _lower_progress: float = 0.0


func _init(data: WeaponData) -> void:
	_data = data


## Advances by one physics step. A lowered weapon cannot be aimed.
func update(wants_aim: bool, wants_lowered: bool, delta: float) -> void:
	var lower_target: float = 1.0 if wants_lowered else 0.0
	_lower_progress = move_toward(_lower_progress, lower_target, delta / _data.ready_seconds)
	var aim_target: float = 1.0 if wants_aim and not wants_lowered else 0.0
	_aim_progress = move_toward(_aim_progress, aim_target, delta / _data.aim_seconds)


## 0 at the hip to 1 at the eye, eased at both ends.
func get_aim_amount() -> float:
	return smoothstep(0.0, 1.0, _aim_progress)


## 0 ready to 1 fully lowered, eased at both ends.
func get_lowered_amount() -> float:
	return smoothstep(0.0, 1.0, _lower_progress)


## True when the weapon is up and can fire.
func is_ready() -> bool:
	return _lower_progress <= 0.0


## Puts the weapon straight into a pose, with no transition. For weapons
## whose pose arrives over the network.
func force(aim_progress: float, lower_progress: float) -> void:
	_aim_progress = clampf(aim_progress, 0.0, 1.0)
	_lower_progress = clampf(lower_progress, 0.0, 1.0)
