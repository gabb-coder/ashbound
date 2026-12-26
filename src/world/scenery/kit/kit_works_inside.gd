class_name KitWorksInside
extends RefCounted
## What is left in and against the works yard's buildings: lean-tos, the roof on the floor, the
## racks along the walls with what was on them, mould boards, wheels on their
## pegs. Racks are solid as one box; what lies on the floor is stepped over.

const MODULES: Dictionary[StringName, Vector3] = {
	&"roof_down": Vector3(4.4, 0.28, 3.4), &"stone_rack": Vector3(2.6, 1.1, 0.6),
	&"mould_boards": Vector3(2.4, 1.6, 0.09), &"cornice_row": Vector3(2.8, 0.75, 0.7),
	&"lean_to": Vector3(4.8, 3.1, 2.4),
}
const RAISED: Array[StringName] = [&"mould_boards"]
const SLATE: Color = Color(0.40, 0.42, 0.46)
const TOP: float = 0.05
const SHEET: float = 0.76


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"roof_down": _roof(work)
		&"stone_rack": _rack(work)
		&"mould_boards": _boards(work)
		&"cornice_row": _cornices(work)
		&"lean_to": _lean_to(work)


## Rafters as they came down, charred at one end, slates and laths between.
static func _roof(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.reach(Vector3.UP * size.y * 0.5, size)
	if not work.is_drawn:
		return
	var fall: float = work.rng.randf_range(-0.35, 0.35)
	for index: int in 5:
		var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
		var angle: float = fall + by.rng.randfn(0.0, 0.22)
		var way: Vector3 = Vector3(sin(angle), 0.0, cos(angle)) * size.z * by.rng.randf_range(
			0.3, 0.44
		)
		var at: Vector3 = Vector3(
			(index / 4.0 - 0.5) * size.x * 0.74, 0.1, by.rng.randf_range(-0.05, 0.05) * size.z
		)
		work.beam(
			at - way + Vector3.DOWN * 0.03, at + way + Vector3.UP * by.rng.randf_range(0.0, 0.05),
			0.1, 0.15, Vector3.RIGHT, Vector2(
				work.burn * 0.3, minf(work.burn * by.rng.randf_range(0.8, 1.8), 1.0)
			), false
		)
	var slates: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	for index: int in roundi(size.x * size.z * 6.0):
		var off: Vector2 = Vector2(
			slates.rng.randfn(0.0, 0.21), slates.rng.randfn(0.0, 0.21)
		).limit_length(0.45)
		slates.tint = SLATE * slates.rng.randf_range(0.55, 1.05)
		slates.burn = work.burn * slates.rng.randf_range(0.0, 0.6)
		var turn: Basis = Basis.from_euler(Vector3(
			slates.rng.randf_range(-0.2, 0.2), slates.rng.randf() * TAU, slates.rng.randf_range(
				-0.2, 0.2
			)
		))
		var at: Vector3 = Vector3(
			off.x * size.x, 0.02 + slates.rng.randf_range(0.0, 0.07), off.y * size.z
		)
		var right: Vector3 = turn.x * slates.rng.randf_range(0.08, 0.15)
		var up: Vector3 = turn.z * -slates.rng.randf_range(0.1, 0.2)
		slates.quad(at - right + up, at + right + up, at + right - up, at - right - up)


## Two shelves on uprights, its back to the wall at -z: samples of stone,
## tins, a crock or two; one end has given way.
static func _rack(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.solid(Vector3.UP * size.y * 0.5, size, KitWork.WOOD)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.16)
	if not work.is_drawn:
		return
	var half: Vector3 = size * 0.5
	for x: float in [-half.x + 0.06, 0.0, half.x - 0.06]:
		for z: float in [-half.z + 0.06, half.z - 0.06]:
			work.beam(
				Vector3(x, 0.0, z), Vector3(x, size.y - 0.02, z), 0.08, 0.08, Vector3.RIGHT,
				Vector2.ZERO, false
			)
	for y: float in [0.24, 0.66, size.y]:
		var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
		for row: int in 2:
			by.tint = Color.WHITE * by.rng.randf_range(0.6, 0.95)
			by.box(
				Vector3(0.0, y - TOP * 0.5, (row - 0.5) * half.z), Vector3(
					size.x, TOP, half.z - 0.012
				),
				Basis(Vector3.BACK, by.rng.randf_range(-0.012, 0.012)), KitMesh.Cut.WORN, true,
				KitPhoto.board(by.rng, half.z, size.x)
			)
		if y < size.y:
			_goods(work, y, Vector2(half.x - 0.14, half.z - 0.1), minf(0.34, size.y - y))


static func _goods(work: KitWork, y: float, half: Vector2, room: float) -> void:
	var x: float = -half.x
	while x < half.x - 0.2:
		var stone: KitMesh = work.mesh(KitWorksStone.STONE)
		var wide: float = stone.rng.randf_range(0.14, 0.34)
		var high: float = room * stone.rng.randf_range(0.4, 0.85)
		if stone.rng.randf() < 0.78:
			stone.tint = Color.WHITE * stone.rng.randf_range(0.5, 1.0)
			stone.box(
				Vector3(x + wide * 0.5, y + high * 0.5, stone.rng.randf_range(-0.06, 0.06)),
				Vector3(wide, high, half.y * stone.rng.randf_range(1.0, 1.7)),
				Basis(Vector3.UP, stone.rng.randf_range(-0.2, 0.2)), KitMesh.Cut.WORN
			)
		x += wide + stone.rng.randf_range(0.02, 0.18)


## Templates the masons cut to, hung on a rail against a wall at -z.
static func _boards(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.06)
	if not work.is_drawn:
		return
	work.beam(
		Vector3(
			-size.x * 0.5, size.y - 0.06, -0.01
		), Vector3(size.x * 0.5, size.y - 0.1, -0.01), 0.06, 0.1,
		Vector3.BACK, Vector2.ZERO, false
	)
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	var x: float = -size.x * 0.5 + 0.1
	while x < size.x * 0.5 - 0.3:
		var wide: float = by.rng.randf_range(0.2, 0.5)
		var long: float = by.rng.randf_range(0.4, 1.2)
		if by.rng.randf() < 0.8:
			by.tint = Color.WHITE * by.rng.randf_range(0.55, 1.05)
			by.box(
				Vector3(x + wide * 0.5, size.y - 0.12 - long * 0.5, 0.035), Vector3(
					wide, long, 0.02
				),
				Basis(Vector3.BACK, by.rng.randf_range(-0.1, 0.1)), KitMesh.Cut.WORN, true,
				KitPhoto.board(by.rng, wide, long)
			)
		x += wide + 0.06


## Lengths of moulding, finished and never fetched: a step, a slope and a lip.
static func _cornices(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.solid(Vector3.UP * (size.y * 0.5 - 0.1), size + Vector3.UP * 0.2, KitWork.STONE)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.12)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	var ends: PackedFloat32Array = KitWorksStone.cuts(by.rng, -size.x * 0.5, size.x * 0.5, 0.95)
	for index: int in ends.size() - 1:
		KitWorksStone.colour(work, by, 0.75)
		var x: float = (ends[index] + ends[index + 1]) * 0.5
		var long: float = ends[index + 1] - ends[index] - 0.05
		var turn: Basis = Basis(Vector3.UP, by.rng.randf_range(-0.03, 0.03))
		for part: Vector3 in [
			Vector3(0.0, 0.42, 0.9), Vector3(0.42, 0.24, 0.96), Vector3(0.66, 0.34, 1.0)
		]:
			KitWorksStone.block(
				by, Transform3D(
					turn,
					Vector3(x, (part.x + part.y * 0.5) * size.y, (part.z - 1.0) * size.z * 0.5)
				),
				Vector3(long, part.y * size.y, size.z * part.z)
			)


## A roof on two posts against a wall that stands at -z: some of its sheets
## have slid down and lean on its edge.
static func _lean_to(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	var low: float = work.size.y - 0.28
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(side * (half.x - 0.15), -0.3, half.z - 0.15),
			Vector3(side * (half.x - 0.15) + 0.03, low, half.z - 0.13), 0.18, 0.18
		)
	work.beam(
		Vector3(-half.x, low, half.z - 0.14), Vector3(half.x, low - 0.05, half.z - 0.14), 0.16, 0.2,
		Vector3.BACK, Vector2(work.burn * 0.4, work.burn)
	)
	var high: float = work.size.y + 0.62
	var count: int = roundi(work.size.x / 0.95)
	for index: int in count + 1:
		var x: float = (float(index) / count - 0.5) * (work.size.x - 0.2)
		work.beam(
			Vector3(x, high, -half.z), Vector3(
				x, low + 0.12, half.z + 0.1
			), 0.08, 0.14, Vector3.RIGHT,
			Vector2(work.burn * 0.3, work.burn)
		)
	var top: Vector3 = Vector3(0.0, high + 0.09, -half.z)
	var foot: Vector3 = Vector3(0.0, low + 0.22, half.z + 0.16)
	var sheets: int = roundi(work.size.x / SHEET)
	for sheet: int in sheets:
		if work.rng.randf() < 0.32:
			continue
		var x: Vector3 = Vector3.RIGHT * ((sheet + 0.5) / sheets - 0.5) * work.size.x
		var slid: Vector3 = (foot - top) * maxf(work.rng.randf_range(-0.3, 0.13), 0.0)
		work.solid(
			x + slid + (top + foot) * 0.5, Vector3(
				SHEET, 0.05, top.distance_to(foot)
			), KitWork.METAL,
			Basis(Quaternion(Vector3.BACK, (foot - top).normalized()))
		)
		if not work.is_drawn:
			continue
		var by: KitMesh = work.mesh(SceneryMaterials.IRON)
		by.tint = Color.WHITE * by.rng.randf_range(0.6, 1.0)
		_sheet(by, x + top + slid, x + foot + slid, SHEET + 0.05)


## A corrugated sheet from `top` to `foot`, seen from above and below.
static func _sheet(by: KitMesh, top: Vector3, foot: Vector3, wide: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for end: Vector3 in [top, foot]:
		var row: PackedVector3Array = PackedVector3Array()
		for rib: int in 9:
			row.append(
				end + Vector3((rib / 8.0 - 0.5) * wide, 0.018 if rib % 2 == 0 else -0.018, 0.0)
			)
		rows.append(row)
	by.skin(rows, true)
