class_name FarmKitchen
extends Node3D
## What the five at Cold Acre left in their kitchen, and how: the table laid
## for all of them, every bowl and mug turned over so that no ash falls in,
## the fire laid but not lit, the floor swept, the beds made. They meant to
## come back.

const FLOOR_Y: float = FarmHouse.FLOOR_Y
const ENAMEL: Color = Color(0.86, 0.84, 0.78)
const RIM: Color = Color(0.05, 0.07, 0.13)
const IRON: Color = Color(0.12, 0.11, 0.105)
const PINE: Color = Color(0.9, 0.74, 0.56)
## How far in from the table's edge a plate's middle is, m.
const PLACE_IN: float = 0.17

## The places at the table: x and z of each, which way they sit, and how
## large they are (1 is grown up).
@export var seats: Array[Vector3] = [
	Vector3(11.52, -8.45, 1.0), Vector3(12.42, -8.45, 0.95), Vector3(11.5, -7.55, 1.0),
	Vector3(12.45, -7.55, 0.9), Vector3(13.0, -8.0, 0.72),
]
@export var solids: Node3D
@export var timber: Material
@export var ware: Material
@export var cloth: Material
## What is in the house is drawn no further than this, m from its middle: the
## west wall has fallen, and from the far end of the yard it is 32 m.
@export var seen_to: float = 36.0

var _plan: FarmPlan
var _wood: FarmMesh = FarmMesh.new(31)
var _ware: FarmMesh = FarmMesh.new(32)
var _cloth: FarmMesh = FarmMesh.new(33)


func _ready() -> void:
	_plan = FarmPlan.new(solids)
	_build_table()
	for index: int in seats.size():
		_lay_place(seats[index])
		_put_stool(seats[index], index == seats.size() - 1)
	FarmRoom.new(_plan, _wood, _ware, _cloth).build()
	FarmDresser.new(_plan, _wood, _ware, _cloth).build()
	var beds: FarmBeds = FarmBeds.new(_wood, _cloth)
	beds.make(_plan.box("House/Beds/Cot"), 1.0, Color(0.4, 0.2, 0.15), 0.12)
	beds.make(_plan.box("House/Beds/Double"), -1.0, Color(0.2, 0.23, 0.28), 0.62)
	beds.make(_plan.box("House/Beds/NarrowNorth"), -1.0, Color(0.34, 0.27, 0.17), 0.66)
	beds.make(_plan.box("House/Beds/NarrowSouth"), -1.0, Color(0.21, 0.26, 0.2), 0.6)
	for made: MeshInstance3D in [
		_wood.place(self, "Joinery", timber), _ware.place(self, "Ware", ware), _cloth.place(self, "Cloth", cloth),
	]:
		FarmMesh.end_at(made, seen_to)
	# Cups and jars: what they throw is lost in the dark of the room.
	(get_node(^"Ware") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_table() -> void:
	var top: AABB = _plan.box("House/Table/Top")
	_wood.ash = 0.16
	_wood.gloss = 0.35
	var z: float = top.position.z
	for index: int in 5:
		var wide: float = top.size.z / 5.0
		_wood.tint = PINE * _wood.rng.randf_range(0.84, 1.0)
		_wood.board(
			Vector3(top.position.x + _wood.rng.randf() * 0.008, top.end.y - 0.018, z + wide * 0.5),
			Vector3(top.end.x, top.end.y - 0.018, z + wide * 0.5), wide - 0.003, 0.036, Vector3.BACK,
		)
		z += wide
	_wood.gloss = 0.1
	_wood.tint = PINE * 0.8
	for path: String in ["House/Table/WestTrestle", "House/Table/EastTrestle"]:
		var leg: AABB = _plan.box(path)
		var x: float = leg.get_center().x
		for end: float in [leg.position.z + 0.06, leg.end.z - 0.06]:
			_wood.board(Vector3(x, FLOOR_Y, end), Vector3(x, top.position.y, end), 0.085, 0.085, Vector3.BACK)
		for y: float in [FLOOR_Y + 0.05, top.position.y - 0.06]:
			_wood.board(Vector3(x, y, leg.position.z), Vector3(x, y, leg.end.z), 0.1, 0.05, Vector3.UP)
	var middle: float = top.get_center().z
	_wood.board(Vector3(11.3, 0.36, middle), Vector3(12.7, 0.36, middle), 0.09, 0.05, Vector3.UP)


## A plate with a bowl turned over on it, a mug turned over at the right hand,
## a spoon and a knife laid straight.
func _lay_place(seat: Vector3) -> void:
	var top: AABB = _plan.box("House/Table/Top")
	var edge: Vector3 = Vector3(seat.x, top.end.y, seat.y)
	var into: Vector3 = Vector3(0.0, 0.0, signf(top.get_center().z - seat.y))
	if seat.y > top.position.z + 0.01 and seat.y < top.end.z - 0.01:
		into = Vector3(signf(top.get_center().x - seat.x), 0.0, 0.0)
	var right: Vector3 = into.cross(Vector3.UP)
	var size: float = lerpf(0.8, 1.0, (seat.z - 0.72) / 0.28)
	var plate: Vector3 = edge + into * PLACE_IN
	_ware.ash = 0.22
	_ware.gloss = 0.5
	_enamel(plate, [
		Vector2(0.002, 0.008), Vector2(0.075, 0.008), Vector2(0.088, 0.014), Vector2(0.12, 0.021),
		Vector2(0.124, 0.02), Vector2(0.088, 0.004), Vector2(0.08, 0.0),
	], size, [3, 4])
	_enamel(plate + Vector3.UP * 0.009, [
		Vector2(0.002, 0.062), Vector2(0.034, 0.062), Vector2(0.036, 0.055), Vector2(0.055, 0.044),
		Vector2(0.073, 0.018), Vector2(0.078, 0.0),
	], size, [5])
	var mug: Vector3 = plate + right * 0.17 * size + into * 0.08
	_enamel(mug, [
		Vector2(0.002, 0.08), Vector2(0.035, 0.08), Vector2(0.039, 0.076), Vector2(0.04, 0.004), Vector2(0.043, 0.0),
	], size, [3, 4])
	_ware.tint = RIM
	var ear: Vector3 = mug + (right + into * 0.3).normalized() * 0.04 * size
	var away: Vector3 = (right + into * 0.3).normalized() * 0.028 * size
	for pair: Array in [
		[Vector3.UP * 0.062, away + Vector3.UP * 0.058], [away + Vector3.UP * 0.058, away + Vector3.UP * 0.024],
		[away + Vector3.UP * 0.024, Vector3.UP * 0.018],
	]:
		_ware.board(ear + pair[0] * size, ear + pair[1] * size, 0.011, 0.006, Vector3.UP.cross(away))
	# Tinned iron, dull.
	_ware.tint = Color(0.33, 0.32, 0.3)
	_ware.gloss = 0.35
	var spoon: Vector3 = plate + right * 0.15 * size + Vector3.UP * 0.003 - into * 0.03
	_ware.board(spoon - into * 0.075, spoon + into * 0.03, 0.009, 0.004, right)
	_ware.turned(spoon + into * 0.052 - Vector3.UP * 0.002, [Vector2(0.001, 0.005), Vector2(0.016, 0.008), Vector2(0.02, 0.0)], 8)
	var knife: Vector3 = plate - right * 0.155 * size + Vector3.UP * 0.003 - into * 0.03
	_ware.board(knife - into * 0.01, knife + into * 0.1, 0.017, 0.003, right)
	_ware.tint = Color(0.16, 0.1, 0.07)
	_ware.board(knife - into * 0.085, knife - into * 0.01, 0.017, 0.011, right)


## White enamel turned on a lathe, its rings `dark` in blue black.
func _enamel(foot: Vector3, profile: PackedVector2Array, size: float, dark: Array[int]) -> void:
	var sides: int = 10
	var rows: Array[PackedVector3Array] = []
	var tints: PackedColorArray = PackedColorArray()
	for ring: int in profile.size():
		var row: PackedVector3Array = PackedVector3Array()
		for side: int in sides + 1:
			var angle: float = TAU * side / sides
			row.append(foot + Vector3(sin(angle) * profile[ring].x, profile[ring].y, cos(angle) * profile[ring].x) * size)
			tints.append(RIM if dark.has(ring) else ENAMEL)
		rows.append(row)
	_ware.skin(rows, false, tints)


## Half under the table. The child's has a box on it.
func _put_stool(seat: Vector3, is_childs: bool) -> void:
	var table: Vector3 = _plan.box("House/Table/Top").get_center()
	var away: Vector3 = Vector3(0.0, 0.0, signf(seat.y - table.z))
	if is_childs:
		away = Vector3(signf(seat.x - table.x), 0.0, 0.0)
	var foot: Vector3 = Vector3(seat.x, FLOOR_Y, seat.y) + away * (0.19 if is_childs else 0.06)
	var turn: Basis = Basis(Vector3.UP, _wood.rng.randf_range(-0.12, 0.12))
	_wood.ash = 0.16
	_wood.gloss = 0.3
	_wood.tint = PINE * _wood.rng.randf_range(0.6, 0.78)
	var tall: float = 0.44
	for index: int in 2:
		var x: float = 0.082 if index == 1 else -0.082
		_wood.board(foot + turn * Vector3(x, tall, -0.15), foot + turn * Vector3(x, tall, 0.15), 0.162, 0.032, turn.x)
	for x: float in [-0.11, 0.11]:
		for z: float in [-0.11, 0.11]:
			_wood.board(
				foot + turn * Vector3(x * 1.25, 0.0, z * 1.25), foot + turn * Vector3(x, tall - 0.01, z), 0.036, 0.036, turn.x
			)
	for z: float in [-0.125, 0.125]:
		_wood.board(foot + turn * Vector3(-0.13, 0.17, z), foot + turn * Vector3(0.13, 0.17, z), 0.03, 0.018, Vector3.UP)
	if not is_childs:
		return
	_wood.tint = Color(0.74, 0.7, 0.62)
	var box: Transform3D = Transform3D(turn, foot + Vector3.UP * (tall + 0.018))
	for z: float in [-0.105, 0.105]:
		for y: float in [0.034, 0.104]:
			_wood.board(box * Vector3(-0.15, y, z), box * Vector3(0.15, y, z), 0.064, 0.014, Vector3.UP)
	for x: float in [-0.143, 0.143]:
		_wood.board(box * Vector3(x, 0.07, -0.1), box * Vector3(x, 0.07, 0.1), 0.135, 0.014, Vector3.UP)
	for z: float in [-0.056, 0.056]:
		_wood.board(box * Vector3(-0.15, 0.143, z), box * Vector3(0.15, 0.143, z), 0.106, 0.014, turn.z)
