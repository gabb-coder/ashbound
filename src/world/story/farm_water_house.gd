class_name FarmWaterHouse
extends RefCounted
## The water house at Cold Acre, tin like the barn, with its tank on top, a
## ladder to it and a tap below.

const WATER: String = "WaterHouse/Tin/House"
const TANK: String = "WaterHouse/Tin/Tank"

var _plan: FarmPlan
var _tin: FarmMesh
var _wood: FarmMesh
var _iron: FarmMesh
var _sheets: FarmSheets


func _init(plan: FarmPlan, tin: FarmMesh, wood: FarmMesh, iron: FarmMesh) -> void:
	_plan = plan
	_tin = tin
	_wood = wood
	_iron = iron
	_sheets = FarmSheets.new(tin)


func build() -> void:
	_build_water_house()
	_build_tank()


func _build_water_house() -> void:
	var room: AABB = _plan.box(WATER)
	_sheets.walls(room, [[], [], [], []])
	FarmSheets.darken(_wood, room, room.end.y)
	_wood.ash = 0.4
	_wood.tint = FarmBarn.TARRED
	for x: float in [room.position.x, room.end.x]:
		for z: float in [room.position.z, room.end.z]:
			_wood.board(Vector3(x, -0.1, z), Vector3(x, room.end.y, z), 0.13, 0.13, Vector3.RIGHT)
	for z: float in [room.position.z - 0.03, room.end.z + 0.03]:
		_wood.board(Vector3(room.position.x - 0.1, room.end.y - 0.02, z), Vector3(room.end.x + 0.1, room.end.y - 0.02, z), 0.16, 0.09, Vector3.UP)
	for x: float in [room.position.x - 0.03, room.end.x + 0.03]:
		_wood.board(Vector3(x, room.end.y - 0.02, room.position.z), Vector3(x, room.end.y - 0.02, room.end.z), 0.16, 0.09, Vector3.UP)
	# Its flat top is boarded; the tank stands on two bearers.
	_wood.ash = 0.9
	var z: float = room.position.z
	while z < room.end.z - 0.05:
		_wood.tint = FarmBarn.GREY * _wood.rng.randf_range(0.6, 0.85)
		_wood.board(Vector3(room.position.x - 0.08, room.end.y + 0.03, z + 0.14), Vector3(room.end.x + 0.08, room.end.y + 0.03, z + 0.14), 0.27, 0.04, Vector3.BACK)
		z += 0.28
	# A door on the side towards the farm, and a ladder to the top.
	var east: float = room.end.x + 0.05
	_wood.ash = 0.1
	for index: int in 5:
		_wood.tint = Color(0.5, 0.58, 0.55) * _wood.rng.randf_range(0.8, 1.0)
		var at: float = room.get_center().z - 0.36 + index * 0.18
		_wood.board(Vector3(east, 0.08, at), Vector3(east, 2.0, at), 0.172, 0.03, Vector3.BACK)
	_wood.tint = FarmBarn.GREY * 0.75
	for y: float in [0.4, 1.6]:
		_wood.board(Vector3(east + 0.028, y, room.get_center().z - 0.44), Vector3(east + 0.028, y, room.get_center().z + 0.44), 0.13, 0.028, Vector3.UP)
	for side: float in [0.0, 0.42]:
		var foot: Vector3 = Vector3(room.position.x + 0.9 + side, 0.0, room.end.z + 0.62)
		_wood.board(foot, foot + Vector3(0.0, 2.95, -0.55), 0.07, 0.04, Vector3.RIGHT)
	for index: int in 9:
		var up: float = 0.3 + index * 0.3
		var rung: Vector3 = Vector3(room.position.x + 0.9, up, room.end.z + 0.62 - up * 0.186)
		_wood.board(rung, rung + Vector3.RIGHT * 0.42, 0.045, 0.03, Vector3.UP)


## Hooped, with a flat lid and a pipe down to a tap.
func _build_tank() -> void:
	var foot: Vector3 = _plan.box(TANK).get_center()
	var size: Vector3 = _plan.size(TANK)
	foot.y -= size.y * 0.5
	var radius: float = size.x * 0.5
	_tin.ash = 0.7
	_tin.tint = Color(0.78, 0.76, 0.74)
	_tin.turned(foot, [Vector2(radius, size.y), Vector2(radius, 0.05)], 20)
	_tin.tint = Color(0.62, 0.58, 0.55)
	_iron.ash = 0.8
	_iron.tint = Color(0.2, 0.15, 0.12)
	_iron.turned(foot, [Vector2(0.01, size.y + 0.09), Vector2(radius + 0.04, size.y + 0.02), Vector2(radius + 0.04, size.y - 0.03)], 20)
	for y: float in [0.14, 0.6, 1.06]:
		_iron.turned(foot, [Vector2(radius + 0.004, y + 0.05), Vector2(radius + 0.018, y + 0.045), Vector2(radius + 0.018, y + 0.005), Vector2(radius + 0.004, y)], 20)
	var room: AABB = _plan.box(WATER)
	var pipe: Vector3 = Vector3(room.end.x + 0.07, 0.0, room.end.z - 0.35)
	_iron.board(foot + Vector3(radius - 0.05, 0.12, 0.3), Vector3(pipe.x, foot.y + 0.12, pipe.z), 0.05, 0.05, Vector3.UP)
	_iron.board(Vector3(pipe.x, foot.y + 0.14, pipe.z), pipe + Vector3.UP * 0.75, 0.05, 0.05, Vector3.RIGHT)
	_iron.board(pipe + Vector3(0.0, 0.78, 0.0), pipe + Vector3(0.17, 0.76, 0.0), 0.05, 0.05, Vector3.UP)
	_iron.board(pipe + Vector3(0.09, 0.8, -0.05), pipe + Vector3(0.09, 0.8, 0.05), 0.02, 0.02, Vector3.UP)
