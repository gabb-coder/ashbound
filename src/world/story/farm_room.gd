class_name FarmRoom
extends RefCounted
## The rest of the kitchen at Cold Acre: what stands in the middle of the
## table, and the hearth with its fire laid and not lit.

const FLOOR_Y: float = FarmHouse.FLOOR_Y
const IRON: Color = FarmKitchen.IRON
const PINE: Color = FarmKitchen.PINE
const TIN: Color = Color(0.36, 0.35, 0.33)
const CLAY: Color = Color(0.42, 0.25, 0.16)
const LINEN: Color = Color(0.7, 0.66, 0.57)

var _plan: FarmPlan
var _wood: FarmMesh
var _ware: FarmMesh
var _cloth: FarmMesh


func _init(plan: FarmPlan, wood: FarmMesh, ware: FarmMesh, cloth: FarmMesh) -> void:
	_plan = plan
	_wood = wood
	_ware = ware
	_cloth = cloth


func build() -> void:
	_dress_table()
	_build_hearth()
	_build_mantel()


## A lamp with its glass wiped, a jug under a cloth, a board for the bread.
func _dress_table() -> void:
	var middle: Vector3 = _plan.box("House/Table/Top").get_center()
	middle.y = _plan.box("House/Table/Top").end.y
	_ware.ash = 0.2
	_ware.gloss = 0.4
	_lamp(middle + Vector3(-0.05, 0.0, 0.02))
	var jug: Vector3 = middle + Vector3(0.3, 0.0, -0.03)
	_ware.tint = CLAY
	_ware.gloss = 0.55
	_ware.turned(jug, [
		Vector2(0.05, 0.215), Vector2(0.045, 0.19), Vector2(0.07, 0.14), Vector2(0.082, 0.09), Vector2(0.07, 0.03),
		Vector2(0.056, 0.0),
	], 10)
	_ware.board(jug + Vector3(0.05, 0.19, 0.0), jug + Vector3(0.115, 0.165, 0.0), 0.022, 0.012, Vector3.BACK)
	_ware.board(jug + Vector3(0.115, 0.168, 0.0), jug + Vector3(0.082, 0.085, 0.0), 0.022, 0.012, Vector3.BACK)
	_cloth.tint = LINEN
	_cloth.ash = 0.25
	_draped(jug + Vector3.UP * 0.22, 0.052, 0.125)
	_wood.tint = PINE * 0.95
	_wood.ash = 0.16
	_wood.gloss = 0.3
	_wood.board(middle + Vector3(-0.52, 0.012, 0.0), middle + Vector3(-0.2, 0.012, 0.03), 0.2, 0.022, Vector3.BACK)
	_cloth.tint = LINEN * 0.92
	_cloth.box(middle + Vector3(-0.37, 0.03, 0.01), Vector3(0.13, 0.014, 0.16), Basis(Vector3.UP, 0.1), 0.002)
	_cloth.box(middle + Vector3(-0.37, 0.043, 0.01), Vector3(0.125, 0.012, 0.155), Basis(Vector3.UP, 0.12), 0.002)


func _lamp(foot: Vector3) -> void:
	_ware.tint = Color(0.34, 0.24, 0.1)
	_ware.turned(foot, [
		Vector2(0.018, 0.135), Vector2(0.03, 0.13), Vector2(0.03, 0.115), Vector2(0.062, 0.1), Vector2(0.068, 0.07),
		Vector2(0.05, 0.04), Vector2(0.03, 0.03), Vector2(0.07, 0.012), Vector2(0.074, 0.0),
	], 10)
	# Lamp black up the inside of the glass: drawn as smoked, not clear.
	_ware.tint = Color(0.17, 0.165, 0.155)
	_ware.gloss = 0.95
	_ware.turned(foot, [
		Vector2(0.021, 0.36), Vector2(0.023, 0.27), Vector2(0.042, 0.2), Vector2(0.036, 0.155), Vector2(0.027, 0.135),
	], 9, true)
	_ware.gloss = 0.4


## A round cloth over the mouth of something `radius` wide.
func _draped(top: Vector3, radius: float, reach: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: int in 6:
		var out: float = step / 5.0 * reach
		var row: PackedVector3Array = PackedVector3Array()
		for side: int in 17:
			var angle: float = TAU * side / 16.0
			var over: float = maxf(out - radius, 0.0)
			var fold: float = 1.0 + 0.16 * sin(angle * 5.0) * over / maxf(reach - radius, 0.001)
			var spread: float = (minf(out, radius) + over * 0.42) * fold
			row.append(top + Vector3(sin(angle) * spread, -over * 0.88, cos(angle) * spread))
		rows.append(row)
	_cloth.skin(rows, true)


## Kindling crossed over two logs on the irons, a kettle on the crane, a
## basket of wood; the stone swept.
func _build_hearth() -> void:
	var breast: AABB = _plan.around("House/Walls", "Hearth")
	var fire: Vector3 = Vector3(breast.get_center().x, FLOOR_Y + 0.05, breast.position.z + 0.2)
	_ware.tint = IRON
	_ware.ash = 0.3
	_ware.gloss = 0.1
	for x: float in [-0.26, 0.26]:
		_ware.board(fire + Vector3(x, 0.09, -0.2), fire + Vector3(x, 0.09, 0.14), 0.025, 0.025, Vector3.UP)
		_ware.board(fire + Vector3(x, 0.0, -0.2), fire + Vector3(x, 0.26, -0.2), 0.028, 0.028, Vector3.RIGHT)
		_ware.board(fire + Vector3(x, 0.0, 0.12), fire + Vector3(x, 0.09, 0.12), 0.028, 0.028, Vector3.RIGHT)
	_wood.ash = 0.1
	_wood.gloss = 0.0
	_wood.tint = Color(0.62, 0.5, 0.4)
	for z: float in [-0.09, 0.06]:
		_log(fire + Vector3(-0.36, 0.155, z), fire + Vector3(0.36, 0.15, z + 0.02), 0.05)
	_wood.tint = PINE
	for index: int in 9:
		var x: float = -0.24 + index * 0.06
		var lean: float = 0.07 if index % 2 == 0 else -0.07
		_wood.board(fire + Vector3(x - lean, 0.2, -0.14), fire + Vector3(x + lean, 0.23 + 0.01 * (index % 3), 0.12), 0.018, 0.014, Vector3.RIGHT)
	_ware.ash = 0.25
	_ware.board(fire + Vector3(0.44, 0.0, 0.08), fire + Vector3(0.44, 0.8, 0.08), 0.03, 0.03, Vector3.RIGHT)
	_ware.board(fire + Vector3(0.44, 0.78, 0.08), fire + Vector3(-0.08, 0.78, 0.0), 0.03, 0.02, Vector3.UP)
	_ware.board(fire + Vector3(-0.05, 0.78, 0.0), fire + Vector3(-0.05, 0.62, 0.0), 0.01, 0.01, Vector3.RIGHT)
	_kettle(fire + Vector3(-0.05, 0.38, 0.0))
	var basket: Vector3 = Vector3(breast.position.x - 0.32, FLOOR_Y, breast.end.z - 0.3)
	_wood.tint = Color(0.5, 0.36, 0.22)
	_wood.turned(basket, [
		Vector2(0.25, 0.3), Vector2(0.262, 0.28), Vector2(0.24, 0.27), Vector2(0.22, 0.13), Vector2(0.19, 0.0),
	], 10, true)
	for index: int in 7:
		_wood.tint = Color(0.62, 0.5, 0.4) * _wood.rng.randf_range(0.8, 1.05)
		var at: Vector3 = basket + Vector3(_wood.rng.randf_range(-0.12, 0.12), 0.1 + index * 0.035, -0.13 + 0.045 * index)
		_log(at + Vector3(-0.22, 0.0, 0.0), at + Vector3(0.22, 0.03, 0.02), 0.045)


func _log(from: Vector3, to: Vector3, radius: float) -> void:
	var along: Vector3 = to - from
	_wood.board(from, to, radius * 1.75, radius * 1.75, Vector3(0.0, 0.7, 0.7))
	_wood.board(from + along * 0.004, to - along * 0.004, radius * 1.75, radius * 1.75, Vector3.UP)


func _kettle(foot: Vector3) -> void:
	_ware.tint = IRON
	_ware.gloss = 0.25
	_ware.turned(foot, [
		Vector2(0.001, 0.185), Vector2(0.014, 0.18), Vector2(0.012, 0.165), Vector2(0.06, 0.155), Vector2(0.1, 0.11),
		Vector2(0.108, 0.06), Vector2(0.09, 0.0), Vector2(0.001, 0.0),
	], 10)
	_ware.board(foot + Vector3(-0.08, 0.06, 0.0), foot + Vector3(-0.17, 0.14, 0.0), 0.028, 0.026, Vector3.BACK)
	for side: float in [-1.0, 1.0]:
		_ware.board(foot + Vector3(side * 0.085, 0.12, 0.0), foot + Vector3(side * 0.07, 0.23, 0.0), 0.012, 0.012, Vector3.BACK)
	_ware.board(foot + Vector3(-0.07, 0.23, 0.0), foot + Vector3(0.07, 0.23, 0.0), 0.012, 0.018, Vector3.BACK)


## The beam over the fire is the mantel: a stopped clock, tins, a candle.
func _build_mantel() -> void:
	var breast: AABB = _plan.around("House/Walls", "Hearth")
	var front: float = breast.position.z
	var x: float = breast.get_center().x
	_wood.ash = 0.2
	_wood.gloss = 0.15
	_wood.tint = Color(0.42, 0.34, 0.27)
	_wood.board(Vector3(x - 0.98, 1.22, front + 0.02), Vector3(x + 0.98, 1.22, front + 0.02), 0.2, 0.2, Vector3.UP)
	_wood.board(Vector3(x - 1.02, 1.335, front - 0.02), Vector3(x + 1.02, 1.335, front - 0.02), 0.24, 0.035, Vector3.BACK)
	var y: float = 1.353
	var clock: Vector3 = Vector3(x, y, front - 0.03)
	_wood.gloss = 0.5
	_wood.tint = Color(0.4, 0.24, 0.14)
	_wood.box(clock + Vector3.UP * 0.1, Vector3(0.17, 0.2, 0.09))
	_wood.box(clock + Vector3.UP * 0.21, Vector3(0.2, 0.022, 0.11))
	_wood.box(clock + Vector3.UP * 0.012, Vector3(0.2, 0.024, 0.11))
	_ware.ash = 0.0
	_ware.gloss = 0.4
	_disc(clock + Vector3(0.0, 0.115, -0.047), 0.062, FarmKitchen.ENAMEL)
	_ware.tint = IRON
	for hand: Vector2 in [Vector2(-0.5, 0.03), Vector2(2.2, 0.045)]:
		var tip: Vector3 = Vector3(sin(hand.x), cos(hand.x), 0.0) * hand.y
		_ware.board(clock + Vector3(0.0, 0.115, -0.049), clock + Vector3(0.0, 0.115, -0.049) + tip, 0.005, 0.002, Vector3(tip.y, -tip.x, 0.0))
	_ware.ash = 0.25
	for tin: Array in [[-0.42, 0.055, 0.13, Color(0.2, 0.12, 0.09)], [-0.56, 0.048, 0.11, Color(0.12, 0.17, 0.15)], [-0.68, 0.042, 0.09, TIN]]:
		_ware.tint = tin[3]
		_ware.turned(Vector3(x + tin[0], y, front - 0.02), [
			Vector2(0.001, tin[2]), Vector2(tin[1], tin[2]), Vector2(tin[1], tin[2] - 0.02), Vector2(tin[1] * 0.96, tin[2] - 0.022),
			Vector2(tin[1] * 0.96, 0.0),
		], 8)
	_ware.tint = TIN
	_ware.turned(Vector3(x + 0.5, y, front - 0.03), [Vector2(0.014, 0.03), Vector2(0.016, 0.01), Vector2(0.06, 0.012), Vector2(0.06, 0.0)], 8)
	_ware.tint = Color(0.62, 0.56, 0.42)
	_ware.turned(Vector3(x + 0.5, y + 0.01, front - 0.03), [Vector2(0.001, 0.075), Vector2(0.008, 0.074), Vector2(0.011, 0.06), Vector2(0.012, 0.0)], 8)


## A flat round that looks north.
func _disc(middle: Vector3, radius: float, colour: Color) -> void:
	_ware.tint = colour
	var rows: Array[PackedVector3Array] = []
	for ring: float in [0.02, 1.0]:
		var row: PackedVector3Array = PackedVector3Array()
		for side: int in 17:
			var angle: float = -TAU * side / 16.0
			row.append(middle + Vector3(sin(angle), cos(angle), 0.0) * radius * ring)
		rows.append(row)
	_ware.skin(rows, true)
