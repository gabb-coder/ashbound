class_name FarmDresser
extends RefCounted
## The north side of the kitchen at Cold Acre, between the door and the
## window: two shelves of jars and plates, the curtains, the broom
## stood by the door after the floor was swept, a rag rug, a bucket turned
## over.

const FLOOR_Y: float = FarmHouse.FLOOR_Y
const WALL_Z: float = -11.05
## The shelves: from and to (x), and how high, m.
const SHELF: Vector2 = Vector2(10.45, 12.15)
const HEIGHTS: Array[float] = [1.42, 1.8]
const DEEP: float = 0.21
## The curtains: how far below the sill they hang, how far from the wall, m,
## how many folds of what depth, m, and how far down the tie is (0 to 1).
const CURTAIN: Color = Color(0.2, 0.24, 0.29)
const BELOW_SILL: float = 0.34
const ROD_OUT: float = 0.105
const FOLDS: float = 3.4
const FOLD: float = 0.038
const FOLD_COLUMNS: int = 16
const FOLD_ROWS: int = 6
const TIE: float = 0.5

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
	_build_shelves()
	_fill_shelves()
	_hang_curtains()
	_stand_broom()
	_lay_rug()


func _build_shelves() -> void:
	_wood.ash = 0.22
	_wood.gloss = 0.2
	_wood.tint = FarmKitchen.PINE * 0.72
	for y: float in HEIGHTS:
		_wood.board(
			Vector3(SHELF.x, y, WALL_Z + DEEP * 0.5), Vector3(SHELF.y, y, WALL_Z + DEEP * 0.5), DEEP, 0.028, Vector3.BACK
		)
		for x: float in [SHELF.x + 0.2, SHELF.y - 0.2]:
			_wood.board(Vector3(x, y - 0.015, WALL_Z + 0.015), Vector3(x, y - 0.2, WALL_Z + 0.015), 0.04, 0.03, Vector3.RIGHT)
			_wood.board(Vector3(x, y - 0.18, WALL_Z + 0.02), Vector3(x, y - 0.02, WALL_Z + 0.17), 0.035, 0.025, Vector3.RIGHT)


## Stone jars with a cloth tied over; plates on edge. There are gaps: some of
## it went with them.
func _fill_shelves() -> void:
	_ware.ash = 0.25
	var jars: Array[Array] = [
		[10.58, 0, 0.062, 0.16, 0], [10.74, 0, 0.055, 0.14, 1], [10.9, 0, 0.062, 0.17, 0], [11.42, 0, 0.05, 0.12, 1],
		[11.98, 0, 0.066, 0.18, 0], [10.6, 1, 0.052, 0.13, 1], [11.95, 1, 0.05, 0.11, 0], [11.8, 1, 0.045, 0.1, 1],
	]
	for jar: Array in jars:
		var foot: Vector3 = Vector3(jar[0], HEIGHTS[jar[1]] + 0.014, WALL_Z + 0.11)
		var wide: float = jar[2]
		var tall: float = jar[3]
		_ware.tint = FarmRoom.CLAY.lerp(Color(0.62, 0.55, 0.43), 0.75 if jar[4] == 0 else 0.15)
		_ware.gloss = 0.5
		_ware.turned(foot, [
			Vector2(wide * 0.78, tall), Vector2(wide * 0.78, tall * 0.88), Vector2(wide, tall * 0.76), Vector2(wide, tall * 0.1),
			Vector2(wide * 0.9, 0.0),
		], 8)
		_ware.tint = FarmRoom.LINEN * 0.9
		_ware.gloss = 0.0
		_ware.turned(foot + Vector3.UP * (tall - 0.028), [
			Vector2(0.001, 0.036), Vector2(wide * 0.6, 0.036), Vector2(wide * 0.84, 0.026), Vector2(wide * 0.84, 0.01), Vector2(wide * 1.02, -0.012),
		], 8)
	_ware.gloss = 0.5
	for index: int in 4:
		var foot: Vector3 = Vector3(10.92 + index * 0.23, HEIGHTS[1] + 0.112, WALL_Z + 0.055)
		_ware.frame = Transform3D(Basis(Vector3.RIGHT, 1.35), foot)
		_ware.tint = FarmKitchen.ENAMEL if index != 2 else FarmKitchen.RIM * 2.2
		_ware.turned(Vector3.ZERO, [
			Vector2(0.002, 0.0), Vector2(0.07, 0.0), Vector2(0.082, 0.008), Vector2(0.108, 0.014), Vector2(0.11, 0.01),
		], 12, true)
	_ware.frame = Transform3D.IDENTITY


## The one to the west still tied back, the other let down: two lengths of the
## blue the double bed has, deep in folds, to below the sill.
func _hang_curtains() -> void:
	var under: AABB = _plan.box("House/Walls/UnderWindow")
	var top: float = _plan.box("House/Walls/OverWindow").position.y + 0.08
	var low: float = under.end.y - BELOW_SILL
	var z: float = WALL_Z + ROD_OUT
	_ware.tint = FarmKitchen.IRON
	_ware.gloss = 0.2
	_ware.board(Vector3(under.position.x - 0.26, top, z), Vector3(under.end.x + 0.26, top, z), 0.016, 0.016, Vector3.UP)
	_cloth.ash = 0.1
	for side: float in [-1.0, 1.0]:
		var is_tied: bool = side < 0.0
		var outer: float = under.get_center().x + side * (under.size.x * 0.5 + 0.2)
		var rows: Array[PackedVector3Array] = []
		var tints: PackedColorArray = PackedColorArray()
		for step: int in FOLD_ROWS + 1:
			var down: float = float(step) / FOLD_ROWS
			var y: float = lerpf(top + 0.02, low, down)
			# Drawn in at the tie, loose again below it.
			var gathered: float = exp(-pow((down - TIE) / 0.17, 2.0)) if is_tied else 0.0
			var wide: float = lerpf(lerpf(0.46, 0.36, down) if is_tied else lerpf(0.33, 0.39, down), 0.1, gathered)
			var row: PackedVector3Array = PackedVector3Array()
			for column: int in FOLD_COLUMNS + 1:
				var across: float = float(column) / FOLD_COLUMNS
				var turn: float = across * TAU * FOLDS + 0.7 * sin(down * 2.4 + side)
				var deep: float = FOLD * lerpf(0.75, 1.0, down) * lerpf(1.0, 0.45, gathered)
				row.append(Vector3(outer - side * across * wide, y, z + deep * sin(turn) + 0.006))
				# Faded where it stands out, dark in the folds.
				var light: float = lerpf(0.5, 1.12, 0.5 + 0.5 * sin(turn))
				tints.append(Color(CURTAIN.r * light, CURTAIN.g * light, CURTAIN.b * light))
			rows.append(row)
		_cloth.skin(rows, true, tints)
		if is_tied:
			_cloth.tint = Color(0.42, 0.2, 0.15)
			_cloth.box(Vector3(outer - side * 0.05, lerpf(top, low, TIE), z + 0.004), Vector3(0.115, 0.03, 0.085), Basis.IDENTITY, 0.003)


func _stand_broom() -> void:
	var foot: Vector3 = Vector3(10.22, FLOOR_Y, WALL_Z + 0.36)
	var head: Vector3 = Vector3(10.3, 1.52, WALL_Z + 0.04)
	var up: Vector3 = (head - foot).normalized()
	_wood.ash = 0.0
	_wood.gloss = 0.4
	_wood.tint = FarmKitchen.PINE * 0.85
	_wood.board(foot + up * 0.28, head, 0.026, 0.026, Vector3.RIGHT)
	_wood.gloss = 0.0
	for index: int in 22:
		var spread: Vector3 = Vector3(_wood.rng.randf_range(-0.13, 0.13), 0.0, _wood.rng.randf_range(-0.045, 0.045))
		_wood.tint = Color(0.72, 0.52, 0.3) * _wood.rng.randf_range(0.6, 1.0)
		_wood.board(
			foot + up * 0.36 + spread * 0.18, foot + up * _wood.rng.randf_range(0.0, 0.03) + spread, 0.02, 0.012, Vector3.RIGHT
		)
	_ware.tint = FarmKitchen.IRON
	_ware.board(foot + up * 0.3, foot + up * 0.33, 0.056, 0.05, Vector3.RIGHT)
	var bucket: Vector3 = Vector3(8.78, FLOOR_Y, -7.4)
	_ware.tint = FarmRoom.TIN * 0.9
	_ware.gloss = 0.25
	_ware.ash = 0.3
	_ware.turned(bucket, [
		Vector2(0.001, 0.27), Vector2(0.105, 0.27), Vector2(0.108, 0.262), Vector2(0.145, 0.02), Vector2(0.152, 0.015), Vector2(0.15, 0.0),
	], 11)


## Of rags sewn round and round, before the hearth.
func _lay_rug() -> void:
	var middle: Vector3 = Vector3(12.3, FLOOR_Y + 0.004, -5.98)
	var bands: Array[Color] = [
		Color(0.4, 0.2, 0.15), Color(0.46, 0.4, 0.3), Color(0.2, 0.23, 0.28), Color(0.46, 0.4, 0.3), Color(0.34, 0.27, 0.17),
		Color(0.22, 0.26, 0.2), Color(0.4, 0.2, 0.15),
	]
	_cloth.ash = 0.18
	for band: int in bands.size():
		var rows: Array[PackedVector3Array] = []
		for edge: int in 2:
			var size: float = maxf((band + edge) / float(bands.size()), 0.01)
			var row: PackedVector3Array = PackedVector3Array()
			for side: int in 19:
				var angle: float = -TAU * side / 18.0
				var ripple: float = 0.004 * sin(angle * 3.0 + band) + 0.008 * (1.0 - absf(edge * 2.0 - 1.0))
				var height: float = 0.012 if not (band == bands.size() - 1 and edge == 1) else -0.002
				row.append(middle + Vector3(sin(angle) * 0.62 * size, height + ripple, cos(angle) * 0.4 * size))
			rows.append(row)
		_cloth.tint = bands[band]
		_cloth.skin(rows)
