class_name KitStock
extends RefCounted
## What a stone works makes and keeps, and what a farm has of stone: sawn and
## half-dressed blocks, slabs, troughs, bankers, rick staddles.

const MODULES: Dictionary[StringName, Vector3] = {
	&"block_sawn": Vector3(2.4, 0.9, 1.2), &"block_rough": Vector3(2.2, 0.95, 1.2),
	&"slab_stack": Vector3(2.6, 0.9, 1.4), &"slab_leaning": Vector3(2.2, 1.5, 0.9),
	&"trough": Vector3(2.4, 0.6, 0.8),
	&"trough_broken": Vector3(2.4, 0.6, 0.8), &"banker": Vector3(1.5, 0.8, 0.9),
	&"staddle": Vector3(0.7, 0.7, 0.7), &"marker_stone": Vector3(0.45, 0.72, 0.3),
}
const RAISED: Array[StringName] = []


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"block_sawn": _sawn(work)
		&"block_rough": _rough(work)
		&"slab_stack": _slab_stack(work)
		&"slab_leaning": _slab_leaning(work)
		&"trough": KitTrough.build(work, false)
		&"trough_broken": KitTrough.build(work, true)
		&"banker": _banker(work)
		&"staddle": staddle(work, Vector3.ZERO, true)
		&"marker_stone": _marker(work)


## Two bearers to lift it by, and the block, a hand of it in the ash.
static func _sawn(work: KitWork) -> void:
	for side: float in [-0.3, 0.3]:
		work.beam(
			Vector3(work.size.x * side, 0.05, -work.size.z * 0.5 - 0.12),
			Vector3(work.size.x * side, 0.05, work.size.z * 0.5 + 0.12), 0.14, 0.12, Vector3.RIGHT,
			Vector2(-1.0, -1.0), false
		)
	work.solid(
		Vector3(0.0, (work.size.y - 0.2) * 0.5, 0.0), work.size + Vector3(0.0, 0.2, 0.0),
		KitWork.STONE
	)
	work.dressed(
		Vector3(0.0, work.size.y * 0.5 + 0.05, 0.0), work.size - Vector3(0.0, 0.1, 0.0),
		Basis.IDENTITY, false, true
	)
	if not work.is_drawn:
		return
	# The steps where the saw was set again, and the mason's number of cuts.
	for index: int in 3:
		var y: float = work.size.y * (0.3 + 0.22 * index)
		work.dressed(
			Vector3(0.0, y, 0.0), Vector3(work.size.x + 0.008, 0.012, work.size.z + 0.012),
			Basis.IDENTITY, false
		)


## Split from the rock with wedges: half drill holes along one edge, hewn
## elsewhere.
static func _rough(work: KitWork) -> void:
	var turn: Basis = Basis(Vector3.UP, work.rng.randf_range(-0.03, 0.03))
	work.solid(
		Vector3(0.0, (work.size.y - 0.3) * 0.5, 0.0),
		Vector3(work.size.x * 0.96, work.size.y + 0.2, work.size.z * 0.94), KitWork.STONE, turn
	)
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), work.size + Vector3(0.2, 0.1, 0.2), turn)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWork.DRESSED)
	by.tint = work.stone_tint * 0.42
	by.burn = work.soot(0.3)
	_hewn_face(by, turn, work.size)
	var holes: int = floori(work.size.x / 0.28)
	for index: int in holes:
		var x: float = (index + 0.5) / holes * work.size.x * 0.9 - work.size.x * 0.45
		by.tint = Color(0.13, 0.12, 0.11)
		by.box(
			turn * Vector3(x, work.size.y - 0.09, work.size.z * 0.5 - 0.005),
			Vector3(0.035, 0.2, 0.035), turn, KitMesh.Cut.SHARP
		)


## A block with uneven faces, of one piece: every face three by two, its
## inner corners in and out by a thumb.
static func _hewn_face(by: KitMesh, turn: Basis, measure: Vector3) -> void:
	var sides: Array[Basis] = [
		Basis.IDENTITY, Basis(Vector3.UP, PI * 0.5), Basis(Vector3.UP, PI),
		Basis(Vector3.UP, -PI * 0.5), Basis(Vector3.RIGHT, -PI * 0.5)
	]
	for index: int in sides.size():
		var side: Basis = sides[index]
		var wide: float = measure.z if index == 1 or index == 3 else measure.x
		var high: float = measure.z if index == 4 else measure.y
		var out: float = measure.y * 0.5 if index == 4 else (
			measure.x if index == 1 or index == 3 else measure.z
		) * 0.5
		var rows: Array[PackedVector3Array] = []
		for row: int in 4:
			var points: PackedVector3Array = PackedVector3Array()
			for column: int in 5:
				var is_edge: bool = row == 0 or row == 3 or column == 0 or column == 4
				var bump: float = -0.035 if is_edge else by.rng.randf_range(-0.01, 0.045)
				var at: Vector3 = Vector3(
					(column / 4.0 - 0.5) * wide, (0.5 - row / 3.0) * high, out + bump
				)
				if is_edge:
					at = at.move_toward(Vector3.ZERO, 0.02)
				points.append(turn * (side * at + Vector3.UP * measure.y * 0.5))
			rows.append(points)
		by.skin(rows, false, [], Vector2(by.rng.randf(), by.rng.randf()))


static func _slab_stack(work: KitWork) -> void:
	work.solid(
		Vector3(0.0, (work.size.y - 0.2) * 0.5, 0.0),
		Vector3(work.size.x, work.size.y + 0.2, work.size.z), KitWork.STONE
	)
	for side: float in [-0.32, 0.32]:
		work.beam(
			Vector3(work.size.x * side, 0.04, -work.size.z * 0.5 - 0.08),
			Vector3(work.size.x * side, 0.04, work.size.z * 0.5 + 0.08), 0.12, 0.1, Vector3.RIGHT,
			Vector2(-1.0, -1.0), false
		)
	var y: float = 0.09
	while y < work.size.y - 0.04:
		var tall: float = minf(work.rng.randf_range(0.1, 0.17), work.size.y - y)
		var is_last: bool = y + tall > work.size.y - 0.05
		var shrink: Vector2 = Vector2(
			work.rng.randf_range(0.93, 1.02), work.rng.randf_range(0.93, 1.02)
		)
		work.dressed(
			Vector3(
				work.rng.randf_range(-0.04, 0.04), y + tall * 0.5, work.rng.randf_range(-0.03, 0.03)
			),
			Vector3(work.size.x * shrink.x, tall - 0.02, work.size.z * shrink.y),
			Basis(Vector3.UP, work.rng.randf_range(-0.015, 0.015) * (2.0 if is_last else 1.0)),
			false, true
		)
		y += tall


## Slabs stood up against each other on a timber rail.
static func _slab_leaning(work: KitWork) -> void:
	var lean: Basis = Basis(Vector3.RIGHT, -0.24)
	for index: int in 4:
		var z: float = work.size.z * 0.34 - index * 0.17
		var measure: Vector3 = Vector3(
			work.size.x * work.rng.randf_range(0.72, 1.0),
			work.size.y * work.rng.randf_range(0.72, 1.0), 0.09
		)
		var at: Vector3 = Vector3(
			work.rng.randf_range(-0.1, 0.1), 0.0, z
		) + lean.y * measure.y * 0.5
		work.dressed(at, measure, lean, true, true)
	for x: float in [-0.7, 0.7]:
		work.pole(
			Vector3(x * work.size.x * 0.5, -0.3, -work.size.z * 0.5),
			Vector3(x * work.size.x * 0.5, work.size.y * 0.72, -work.size.z * 0.5 - 0.12), 0.07,
			0.06
		)
	work.beam(
		Vector3(-work.size.x * 0.46, work.size.y * 0.66, -work.size.z * 0.5 + 0.02),
		Vector3(work.size.x * 0.46, work.size.y * 0.66, -work.size.z * 0.5 + 0.02), 0.1, 0.12,
		Vector3.UP
	)


## Where a mason stood to his stone: a slab on two blocks, a half-cut moulding
## on it and its chips all round.
static func _banker(work: KitWork) -> void:
	work.solid(
		Vector3(0.0, (work.size.y - 0.2) * 0.5, 0.0),
		Vector3(work.size.x, work.size.y + 0.2, work.size.z), KitWork.STONE
	)
	for side: float in [-1.0, 1.0]:
		work.dressed(
			Vector3(side * work.size.x * 0.32, (work.size.y - 0.4) * 0.5, 0.0),
			Vector3(0.4, work.size.y, work.size.z * 0.86), Basis.IDENTITY, false
		)
	work.dressed(
		Vector3(0.0, work.size.y - 0.09, 0.0), Vector3(work.size.x, 0.18, work.size.z),
		Basis.IDENTITY, false, true
	)
	var turn: Basis = Basis(Vector3.UP, work.rng.randf_range(-0.4, 0.4))
	work.dressed(Vector3(0.0, work.size.y + 0.05, 0.0), Vector3(0.62, 0.1, 0.4), turn, false, true)
	work.dressed(
		turn * Vector3(0.0, 0.0, 0.16) + Vector3(0.0, work.size.y + 0.11, 0.0),
		Vector3(0.62, 0.05, 0.1), turn, false, true
	)
	KitRubble.strewn(
		work, Vector3(0.1, 0.0, work.size.z * 0.5 + 0.3), Vector3(work.size.x * 1.3, 0.14, 1.1), 0.9
	)


## A stone mushroom under a rick: the rats could not climb round its cap.
static func staddle(work: KitWork, at: Vector3, is_solid: bool) -> void:
	var high: float = work.size.y
	if is_solid:
		work.solid(
			at + Vector3(0.0, high * 0.5 - 0.1, 0.0), Vector3(0.42, high + 0.2, 0.42), KitWork.STONE
		)
		work.solid(
			at + Vector3(0.0, high - 0.09, 0.0),
			Vector3(work.size.x * 0.84, 0.18, work.size.x * 0.84), KitWork.STONE
		)
	work.reach(at + Vector3(0.0, high * 0.5, 0.0), work.size)
	if not work.is_drawn:
		return
	work.dressed(
		at + Vector3(0.0, high * 0.2, 0.0), Vector3(0.4, high * 0.8, 0.4), Basis.IDENTITY, false
	)
	work.dressed(
		at + Vector3(0.0, high * 0.62, 0.0), Vector3(0.3, high * 0.5, 0.3), Basis.IDENTITY, false
	)
	var by: KitMesh = work.mesh(KitWork.DRESSED)
	by.tint = work.stone_tint * 0.46
	var rows: Array[PackedVector3Array] = []
	for ring: Vector2 in [
		Vector2(0.02, 0.0), Vector2(0.34, -0.03), Vector2(0.5, -0.11), Vector2(0.48, -0.17),
		Vector2(0.2, -0.19)
	]:
		var row: PackedVector3Array = PackedVector3Array()
		for corner: int in 10:
			var angle: float = TAU * corner / 9.0
			row.append(
				at + Vector3(
					sin(angle) * ring.x * work.size.x, high + ring.y,
					cos(angle) * ring.x * work.size.x
				)
			)
		rows.append(row)
	by.skin(rows)


static func _marker(work: KitWork) -> void:
	var lean: Basis = Basis.from_euler(
		Vector3(work.rng.randf_range(-0.1, 0.1), 0.0, work.rng.randf_range(-0.16, 0.16))
	)
	work.stone(
		lean * Vector3(0.0, work.size.y * 0.5 - 0.15, 0.0), work.size + Vector3(0.0, 0.3, 0.0),
		lean, true
	)
