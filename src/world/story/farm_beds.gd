class_name FarmBeds
extends RefCounted
## The beds at Cold Acre over their solids: each made, its blanket squared
## and folded back, its pillow in the middle.

const POST: float = 0.055
const SHEET: Color = Color(0.6, 0.57, 0.5)

var _wood: FarmMesh
var _cloth: FarmMesh


func _init(wood: FarmMesh, cloth: FarmMesh) -> void:
	_wood = wood
	_cloth = cloth


## One that fills `room`, its head at the low end of the longer side if
## `head` is -1, at the high end if it is 1.
func make(room: AABB, head: float, blanket: Color, ash: float) -> void:
	var is_along_x: bool = room.size.x > room.size.z
	var wide: float = room.size.z if is_along_x else room.size.x
	var long: float = room.size.x if is_along_x else room.size.z
	var turn: float = (PI * 0.5 if is_along_x else 0.0) + (PI if head > 0.0 else 0.0)
	var foot: Vector3 = room.get_center()
	foot.y = FarmHouse.FLOOR_Y
	var at: Transform3D = Transform3D(Basis(Vector3.UP, turn), foot)
	_wood.frame = at
	_cloth.frame = at
	_wood.ash = ash
	_cloth.ash = ash
	var top: float = room.end.y - FarmHouse.FLOOR_Y
	_build_frame(wide, long, top)
	_build_bedding(wide, long, top, blanket)
	_wood.frame = Transform3D.IDENTITY
	_cloth.frame = Transform3D.IDENTITY


## In the bed's own frame its head is towards -Z.
func _build_frame(wide: float, long: float, top: float) -> void:
	_wood.tint = Color(0.68, 0.53, 0.4)
	var x: float = wide * 0.5 - POST * 0.5
	var z: float = long * 0.5 - POST * 0.5
	for side: float in [-x, x]:
		_wood.board(Vector3(side, 0.0, -z), Vector3(side, top + 0.42, -z), POST, POST, Vector3.RIGHT)
		_wood.board(Vector3(side, 0.0, z), Vector3(side, top + 0.14, z), POST, POST, Vector3.RIGHT)
		_wood.board(Vector3(side, top * 0.55, -z), Vector3(side, top * 0.55, z), 0.14, 0.026, Vector3.UP)
	for y: float in [top * 0.55, top + 0.12, top + 0.32]:
		_wood.board(Vector3(-x, y, -z), Vector3(x, y, -z), 0.13, 0.022, Vector3.UP)
	for y: float in [top * 0.55, top + 0.06]:
		_wood.board(Vector3(-x, y, z), Vector3(x, y, z), 0.12, 0.022, Vector3.UP)


func _build_bedding(wide: float, long: float, top: float, blanket: Color) -> void:
	var half: float = wide * 0.5 - POST * 0.6
	var from: float = -long * 0.5 + POST
	var to: float = long * 0.5 - POST
	var fold: float = lerpf(from, to, 0.3)
	# The sheet on the mattress, the blanket over it, its edge folded back.
	_cloth.tint = SHEET
	_cover(half - 0.012, from, fold + 0.1, top - 0.035, top * 0.55)
	_cloth.tint = blanket
	_cover(half, fold, to, top - 0.012, top * 0.5)
	_cloth.tint = SHEET * 0.94
	_cover(half + 0.004, fold - 0.02, fold + 0.17, top + 0.004, top * 0.62)
	_cloth.tint = SHEET
	_pillow(Vector3(0.0, top - 0.04, from + 0.06 + long * 0.075), Vector2(minf(half * 0.8, 0.36), long * 0.075), 0.11)
	if half > 0.6:
		return
	# A second blanket, squared, at the foot.
	_cloth.tint = blanket.lerp(Color(0.5, 0.46, 0.4), 0.5)
	for layer: int in 3:
		_cloth.box(
			Vector3(0.0, top + 0.012 + layer * 0.026, to - long * 0.09), Vector3(half * 1.2, 0.024, long * 0.14),
			Basis.IDENTITY, 0.003,
		)


## Drawn tight over the bed from `from` to `to`, and tucked in at `low`.
func _cover(half: float, from: float, to: float, top: float, low: float) -> void:
	var rows: Array[PackedVector3Array] = []
	var steps: int = maxi(ceili((to - from) / 0.16), 2)
	for step: int in steps + 1:
		var z: float = lerpf(from, to, float(step) / steps)
		var sag: float = 0.012 * sin(z * 9.0) + 0.006 * sin(z * 23.0)
		var row: PackedVector3Array = PackedVector3Array()
		row.append(Vector3(-half - 0.006, low, z))
		row.append(Vector3(-half - 0.012 + sag * 0.4, lerpf(low, top, 0.6), z))
		row.append(Vector3(-half + 0.012, top - 0.022, z))
		for across: float in [-0.88, -0.45, 0.0, 0.45, 0.88]:
			row.append(Vector3(half * across, top - 0.01 * absf(across) + sag * (1.0 - absf(across)) * 0.5, z))
		row.append(Vector3(half - 0.012, top - 0.022, z))
		row.append(Vector3(half + 0.012 + sag * 0.4, lerpf(low, top, 0.6), z))
		row.append(Vector3(half + 0.006, low, z))
		rows.append(row)
	_cloth.skin(rows)


func _pillow(middle: Vector3, half: Vector2, thick: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: int in 7:
		var v: float = step / 3.0 - 1.0
		var row: PackedVector3Array = PackedVector3Array()
		for column: int in 9:
			var u: float = column / 4.0 - 1.0
			var full: float = pow(maxf(1.0 - u * u * u * u, 0.0), 0.5) * pow(maxf(1.0 - v * v * v * v, 0.0), 0.5)
			var pinch: float = 1.0 - 0.07 * (1.0 - absf(u)) * absf(v) - 0.05 * (1.0 - absf(v)) * absf(u)
			var dent: float = 0.25 * exp(-(u * u * 5.0 + v * v * 4.0))
			row.append(middle + Vector3(u * half.x * pinch, thick * full * (1.0 - dent), v * half.y * pinch))
		rows.append(row)
	_cloth.skin(rows)
