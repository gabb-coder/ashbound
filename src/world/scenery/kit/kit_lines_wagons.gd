class_name KitLinesWagons
extends RefCounted
## What ran on the quarries' tramway, on four small iron wheels each: a flat
## for sawn stone, a skip that tips to the side, a box wagon with what is left
## of its paint. Each stands on rails (KitLinesTram), along x.
##
## Whoever can climb on to one is within reach of an animal; nobody gets on to
## the box wagon.

const MODULES: Dictionary[StringName, Vector3] = {
	&"wagon_flat": Vector3(2.9, 1.0, 1.4), &"wagon_skip": Vector3(2.4, 1.12, 1.4),
	&"wagon_box": Vector3(3.5, 2.62, 1.7),
}
const RAISED: Array[StringName] = []
const WHEEL: float = 0.21
const RAIL: float = KitLinesTram.RAIL_TOP
## The upper side of the frame, over the ground, m.
const FRAME: float = 0.64
const WHEEL_SIDES: int = 9
## Lead paint after forty years of weather, before the fire: laid over the
## wood's own photo, so they are factors on it.
const PAINTS: Array[Color] = [
	Color(0.86, 0.37, 0.29), Color(0.47, 0.6, 0.41), Color(0.74, 0.31, 0.25),
	Color(1.2, 1.13, 1.0),
]


static func build(work: KitWork, module: StringName) -> void:
	_frame(work)
	match module:
		&"wagon_flat": _flat(work)
		&"wagon_skip": _skip(work)
		&"wagon_box": _box(work)


## Two sills, headstocks with their buffers, axles and wheels.
static func _frame(work: KitWork) -> void:
	var half: float = work.size.x * 0.5
	var out: float = work.size.z * 0.5
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(-half + 0.08, FRAME - 0.12, side * 0.36),
			Vector3(half - 0.08, FRAME - 0.12, side * 0.36), 0.12, 0.2, Vector3.BACK
		)
		work.beam(
			Vector3(side * (half - 0.08), FRAME - 0.12, -out * 0.86),
			Vector3(side * (half - 0.08), FRAME - 0.12, out * 0.86), 0.24, 0.16, Vector3.UP
		)
		work.iron(
			Vector3(side * half, FRAME - 0.12, -0.15), Vector3(side * half, FRAME - 0.12, 0.15),
			0.2, 0.12, Vector3.UP
		)
		var axle: Vector3 = Vector3(side * half * 0.52, RAIL + WHEEL, 0.0)
		work.pole(
			axle - Vector3.BACK * 0.62, axle + Vector3.BACK * 0.62, 0.04, 0.04, Vector2(0.1, 0.1),
			false, SceneryMaterials.IRON, 5
		)
		for wheel: float in [-1.0, 1.0]:
			var hub: Vector3 = axle + Vector3(0.0, 0.0, wheel * KitLinesTram.GAUGE * 0.5)
			work.pole(
				hub - Vector3.BACK * wheel * 0.05, hub + Vector3.BACK * wheel * 0.03, WHEEL + 0.03,
				WHEEL, Vector2(0.1, 0.1), false, SceneryMaterials.IRON, WHEEL_SIDES
			)
	work.solid(
		Vector3(0.0, FRAME * 0.5 + 0.03, 0.0), Vector3(work.size.x - 0.04, FRAME - 0.06, 1.14),
		KitWork.WOOD
	)


static func _flat(work: KitWork) -> void:
	var half: float = work.size.x * 0.5
	_deck(work, half)
	match work.shape % 4:
		0:
			pass
		1:
			_sawn(work, Vector3(-0.05, 0.0, 0.0), Vector3(1.9, 0.33, 0.96), 0.03)
		2:
			_sawn(work, Vector3(-0.72, 0.0, 0.05), Vector3(0.96, 0.33, 0.9), -0.05)
			_sawn(work, Vector3(0.66, 0.0, -0.04), Vector3(1.1, 0.3, 0.84), 0.09)
		3:
			_sawn(work, Vector3(0.4, 0.0, 0.0), Vector3(1.5, 0.3, 1.0), 0.12)
	for side: float in [-1.0, 1.0]:
		for x: float in [-half * 0.6, half * 0.6]:
			work.iron(
				Vector3(x, FRAME - 0.16, side * (work.size.z * 0.5 + 0.01)),
				Vector3(x, FRAME + 0.24, side * (work.size.z * 0.5 + 0.01)), 0.06, 0.05
			)


static func _deck(work: KitWork, half: float) -> void:
	work.solid(
		Vector3(0.0, FRAME, 0.0), Vector3(work.size.x - 0.04, 0.08, work.size.z), KitWork.WOOD
	)
	for board: int in 9:
		if work.rng.randf() < 0.1:
			continue
		var x: float = ((board + 0.5) / 9.0 - 0.5) * half * 1.94
		work.beam(
			Vector3(x, FRAME, -work.size.z * 0.5), Vector3(x, FRAME, work.size.z * 0.5),
			half * 2.0 / 9.0 - 0.02, 0.06, Vector3.RIGHT, Vector2(-1.0, -1.0), false
		)


static func _sawn(work: KitWork, at: Vector3, measure: Vector3, turned: float) -> void:
	work.dressed(
		at + Vector3.UP * (FRAME + 0.03 + measure.y * 0.5), measure, Basis(Vector3.UP, turned)
	)


## A trough of sheet iron, deep in the middle, on two cradles; it tips over to
## one side or stands upright.
static func _skip(work: KitWork) -> void:
	var lean: Basis = Basis(Vector3.RIGHT, [0.0, 0.0, 0.42, -0.36][work.shape % 4])
	var pivot: Vector3 = Vector3(0.0, FRAME + 0.06, 0.0)
	var long: float = work.size.x * 0.4
	var top: float = work.size.y - FRAME - 0.1
	var shell: PackedVector2Array = [
		Vector2(-work.size.z * 0.52, top), Vector2(-0.36, 0.1), Vector2(0.0, 0.0),
		Vector2(0.36, 0.1), Vector2(work.size.z * 0.52, top),
	]
	# Narrow below, wide above.
	for part: Vector3 in [Vector3(0.0, 0.5, 0.62), Vector3(0.5, 1.0, 1.0)]:
		work.solid(
			pivot + lean * Vector3(0.0, top * (part.x + part.y) * 0.5, 0.0),
			Vector3(long * 2.0, top * (part.y - part.x), work.size.z * part.z), KitWork.METAL, lean
		)
	work.reach(
		pivot + lean * Vector3(0.0, top * 0.5, 0.0), Vector3(long * 2.0, top, work.size.z * 1.06),
		lean
	)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(side * long * 0.8, FRAME, -0.44), Vector3(side * long * 0.8, FRAME, 0.44), 0.14,
			0.12
		)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.IRON)
	by.tint = Color(0.86, 0.72, 0.6) if work.shape % 2 == 0 else Color(0.5, 0.55, 0.46)
	var ends: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for point: Vector2 in shell:
		ends[0].append(pivot + lean * Vector3(-long, point.y, point.x))
		ends[1].append(pivot + lean * Vector3(long, point.y, point.x))
	by.skin(ends, true)
	for end: int in 2:
		var row: PackedVector3Array = ends[end]
		for back: bool in [false, true]:
			var face: Array[Vector3] = [row[0], row[4], row[3], row[1]]
			if (end == 0) == back:
				face = [row[4], row[0], row[1], row[3]]
			by.quad(face[0], face[1], face[2], face[3])
	for side: int in [0, 4]:
		work.iron(ends[0][side], ends[1][side], 0.06, 0.06, Vector3.UP, false)
	# What it was filled with last.
	var load: float = 0.62
	by = work.mesh(SceneryMaterials.IRON)
	by.tint = Color(0.5, 0.47, 0.42)
	by.quad(
		ends[0][1].lerp(ends[0][0], load), ends[1][1].lerp(ends[1][0], load),
		ends[1][3].lerp(ends[1][4], load), ends[0][3].lerp(ends[0][4], load)
	)


## Upright boards between corner posts, a door that has slid half open, a low
## round roof of tarred boards.
static func _box(work: KitWork) -> void:
	var half: float = work.size.x * 0.5 - 0.08
	var out: float = work.size.z * 0.5
	var top: float = work.size.y - 0.3
	work.solid(
		Vector3(0.0, (FRAME + top) * 0.5, 0.0), Vector3(half * 2.0, top - FRAME, out * 2.0),
		KitWork.WOOD
	)
	work.solid(
		Vector3(0.0, top + 0.13, 0.0), Vector3(half * 2.0 + 0.16, 0.28, out * 1.6), KitWork.WOOD
	)
	work.reach(
		Vector3(0.0, top + 0.13, 0.0), Vector3(half * 2.0 + 0.24, 0.36, out * 2.0 + 0.2)
	)
	if not work.is_drawn:
		return
	var paint: Color = PAINTS[work.shape % PAINTS.size()]
	for side: float in [-1.0, 1.0]:
		for board: int in 14:
			var x: float = ((board + 0.5) / 14.0 - 0.5) * half * 2.0
			_board(work, Vector3(x, 0.0, side * out), half * 2.0 / 14.0, true, top, paint)
		for board: int in 7:
			var z: float = ((board + 0.5) / 7.0 - 0.5) * out * 2.0
			_board(work, Vector3(side * half, 0.0, z), out * 2.0 / 7.0, false, top, paint)
		for corner: float in [-1.0, 1.0]:
			var post: Vector3 = Vector3(side * half, 0.0, corner * out)
			work.iron(
				post + Vector3.UP * FRAME, post + Vector3.UP * top, 0.09, 0.09, Vector3.RIGHT, false
			)
		# The door stands a hand's breadth before the wall, on its rail.
		var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
		by.tint = paint * 0.82
		by.burn = work.burn * 0.5
		by.box(
			Vector3(side * 0.34, (FRAME + top) * 0.5 - 0.04, side * (out + 0.04)),
			Vector3(1.2, top - FRAME - 0.16, 0.05)
		)
		work.iron(
			Vector3(-half * 0.7, top - 0.08, side * (out + 0.05)),
			Vector3(half * 0.9, top - 0.08, side * (out + 0.05)), 0.07, 0.06, Vector3.UP, false
		)
	_roof(work, half, out, top)


static func _board(
	work: KitWork, at: Vector3, wide: float, is_side: bool, top: float, paint: Color
) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	# The paint has gone from some boards more than from others, and burnt off
	# from below.
	by.tint = paint.lerp(Color.WHITE * 0.9, by.rng.randf_range(0.0, 0.45))
	by.tint *= by.rng.randf_range(0.78, 1.0)
	by.ash = 0.0
	var low: float = FRAME - 0.02 + (0.5 if by.rng.randf() < 0.07 else 0.0)
	var measure: Vector3 = Vector3(wide - 0.012, top - low, 0.05)
	if not is_side:
		measure = Vector3(0.05, top - low, wide - 0.012)
	by.box(
		at + Vector3.UP * (top + low) * 0.5, measure, Basis.IDENTITY, KitMesh.Cut.SHARP, false,
		KitPhoto.board(by.rng, wide, top - low), Vector2(work.burn, work.burn * 0.3)
	)


static func _roof(work: KitWork, half: float, out: float, top: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.tint = Color(0.5, 0.48, 0.46)
	by.burn = 0.2 + work.burn * 0.3
	var rows: Array[PackedVector3Array] = []
	for step: int in 7:
		var share: float = step / 6.0 * 2.0 - 1.0
		var y: float = top + 0.27 * (1.0 - share * share) + 0.01
		rows.append(PackedVector3Array([
			Vector3(-half - 0.06, y, share * (out + 0.06)), Vector3(half + 0.06, y, share * (out + 0.06)),
		]))
	by.skin(rows, true)
	for end: float in [-1.0, 1.0]:
		var x: float = end * half
		for step: int in 6:
			var a: Vector3 = rows[step][0]
			var b: Vector3 = rows[step + 1][0]
			var face: Array[Vector3] = [
				Vector3(x, a.y, a.z), Vector3(x, b.y, b.z), Vector3(x, top - 0.02, b.z),
				Vector3(x, top - 0.02, a.z),
			]
			if end > 0.0:
				face = [face[1], face[0], face[3], face[2]]
			by.quad(face[0], face[1], face[2], face[3])
