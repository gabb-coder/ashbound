class_name HamletStones
extends RefCounted
## The dressed stones of a house's corners, each storey as long as what is next
## to it leaves room for, and those that have fallen and lie along its foot.

## How far the stones of a corner go along a long wall, m, by what the bay next
## to it has: none may stand in a doorway or among the stones of a window.
const CORNER_BLANK: float = 0.6
const CORNER_WINDOW: float = 0.32
const CORNER_DOOR: float = 0.17
const CORNER_END: float = 0.7
## How often stones lie along either half of a wall's foot.
const FALLEN: float = 0.45

var _house: HamletHouse
## How much room there is for the stones of each corner, by its x and z and the
## storey; none said, and it is as if there were a window.
var _room: Dictionary[Vector3i, float] = {}

## How many pieces the corners did without. No more stones lie about than that:
## a place of more pieces is built too late for somebody who runs up to it.
var _spared: int = 0


func _init(house: HamletHouse) -> void:
	_house = house


func corner(x: float, z: float) -> void:
	var yaw: float = [0.0, 90.0, 180.0, 270.0][
		(0 if z > 0.0 else 1) if x * _house.hand > 0.0 else (3 if z > 0.0 else 2)
	]
	var is_turned: bool = absf(fposmod(yaw, 180.0) - 90.0) < 45.0
	var from: int = 0
	for storey: int in _house.storeys:
		var number: int = _house.luck()
		var long: float = _room_at(x, storey, z)
		# Storeys with the same room are one piece: a place is built piece by piece.
		if storey + 1 < _house.storeys and is_equal_approx(_room_at(x, storey + 1, z), long):
			_spared += 1
			continue
		_house.put(
			&"quoins",
			Vector3(x * _house.half_long(), from * HamletHouse.STOREY, z * HamletHouse.HALF_DEEP),
			yaw,
			Vector3(
				CORNER_END if is_turned else long, (storey + 1 - from) * HamletHouse.STOREY,
				long if is_turned else CORNER_END
			), number
		)
		from = storey + 1


func _room_at(x: float, storey: int, z: float) -> float:
	return _room.get(Vector3i(int(x), storey, int(z)), CORNER_WINDOW)


## Remembers for the corner beside bay `index` of a long wall what is in it.
func leave_room(index: int, side: float, storey: int, module: StringName) -> void:
	var long: float = CORNER_WINDOW
	if module == &"bay_door":
		long = CORNER_DOOR
	elif module == &"bay" or module == &"bay_up":
		long = CORNER_BLANK
	if index == 0:
		_room[Vector3i(-1, storey, int(side))] = long
	if index == _house.bays - 1:
		_room[Vector3i(1, storey, int(side))] = long


## What has come off its walls lies along their feet, most of it by the corners.
## Drawn only, and by chances of its own: none of the house's hang on it.
func fallen() -> void:
	var own: RandomNumberGenerator = RandomNumberGenerator.new()
	own.seed = hash([_house.rng.seed, _house.bays, _house.storeys])
	for side: int in 4:
		var is_long: bool = side % 2 == 0
		var far: float = HamletHouse.HALF_DEEP if is_long else _house.half_long()
		var half: float = _house.half_long() if is_long else HamletHouse.HALF_DEEP
		for end: float in [-1.0, 1.0]:
			if own.randf() > FALLEN or _spared == 0:
				continue
			_spared -= 1
			var long: float = own.randf_range(1.4, 2.6)
			var along: float = end * (half - long * 0.5 + own.randf_range(-0.5, 0.4))
			var out: float = (far + own.randf_range(0.2, 0.34)) * (1.0 if side < 2 else -1.0)
			_house.put(
				&"fallen_stones", Vector3(along, 0.0, out) if is_long else Vector3(out, 0.0, along),
				0.0 if is_long else 90.0,
				Vector3(long, own.randf_range(0.17, 0.27), own.randf_range(0.55, 0.85)),
				own.randi() % KitWork.SHAPES, false
			)
