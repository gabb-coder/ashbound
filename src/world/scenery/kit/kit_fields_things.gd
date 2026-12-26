class_name KitFieldsThings
extends RefCounted
## What was in use round a farm on the day of the fire: hay out to dry, bee
## hives, the corn in its stooks (KitFieldsHay), the winter's logs, the line
## the washing hung on.

const MODULES: Dictionary[StringName, Vector3] = {
	&"haycock": Vector3(2.3, 1.0, 2.1), &"hay_spread": Vector3(3.2, 0.26, 2.2),
	&"hive": Vector3(0.52, 0.86, 0.5), &"log_pile": Vector3(2.4, 0.96, 0.46),
	&"washing_line": Vector3(5.6, 2.1, 0.8), &"stook": Vector3(1.5, 0.98, 1.06),
	&"rick": Vector3(5.2, 4.0, 3.4),
}
const RAISED: Array[StringName] = []
## A loose heap: what is solid of it keeps inside its round sides.
const SOFT: Array[StringName] = [&"haycock", &"stook", &"rick"]
## Fresh wood where a log was cut.
const CUT: Color = Color(1.0, 0.86, 0.66)


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"haycock": KitFieldsHay.haycock(work)
		&"hay_spread": KitFieldsHay.hay_spread(work)
		&"hive": _hive(work)
		&"log_pile": _log_pile(work)
		&"washing_line": _washing_line(work)
		&"stook": KitFieldsHay.stook(work)
		&"rick": KitRicks.rick(work)


## A box of boards on four short legs, two storeys and a lid: of some the lid
## was lifted off and set down against it, with care.
static func _hive(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	var is_open: bool = work.shape % 3 == 1
	var top: float = work.size.y - (0.1 if is_open else 0.0)
	work.solid(Vector3(0.0, top * 0.5, 0.0), Vector3(work.size.x, top, work.size.z), KitWork.WOOD)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var foot: Vector3 = Vector3(x * half.x * 0.8, -0.2, z * half.z * 0.8)
			work.beam(
				foot, foot + Vector3.UP * 0.4, 0.05, 0.05, Vector3.RIGHT, Vector2(-1, -1), false
			)
	var lid: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, work.size.y - 0.05, 0.0))
	if is_open:
		lid = Transform3D(Basis(Vector3.RIGHT, 1.32), Vector3(0.04, 0.24, half.z + 0.1))
	work.reach(lid.origin, Vector3(work.size.x + 0.12, 0.62 if is_open else 0.1, work.size.z + 0.1))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	var storey: float = (work.size.y - 0.28) * 0.5
	for level: int in 2:
		by.tint = Color.WHITE * by.rng.randf_range(0.8, 1.05)
		by.box(
			Vector3(0.0, 0.18 + storey * (level + 0.5), 0.0),
			Vector3(work.size.x * (0.94 - level * 0.05), storey - 0.012, work.size.z * 0.94),
			Basis(Vector3.UP, by.rng.randf_range(-0.03, 0.03)), KitMesh.Cut.WORN, true,
			KitPhoto.board(by.rng, storey, work.size.x)
		)
	by.tint = Color(0.12, 0.1, 0.09)
	by.box(
		Vector3(0.0, 0.215, half.z * 0.95), Vector3(work.size.x * 0.5, 0.025, 0.012),
		Basis.IDENTITY, KitMesh.Cut.SHARP
	)
	by.tint = Color.WHITE * 0.7
	by.box(
		Vector3(0.0, 0.175, half.z * 1.02), Vector3(work.size.x * 0.8, 0.02, 0.12), Basis.IDENTITY,
		KitMesh.Cut.WORN, true
	)
	by.box(
		lid.origin, Vector3(work.size.x + 0.06, 0.09, work.size.z + 0.05), lid.basis,
		KitMesh.Cut.WORN, true, KitPhoto.board(by.rng, work.size.z, work.size.x)
	)


## Split logs between two stakes, their pale ends out; one end of the pile
## has been taken from.
static func _log_pile(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	var step: float = 0.16
	var used: float = work.size.x * 0.72
	work.solid(
		Vector3(-half.x + used * 0.5, half.y - 0.04, 0.0),
		Vector3(used, work.size.y, work.size.z * 0.94), KitWork.WOOD
	)
	work.solid(
		Vector3(half.x - (work.size.x - used) * 0.5, 0.2, 0.0),
		Vector3(work.size.x - used, 0.62, work.size.z * 0.94), KitWork.WOOD
	)
	for side: float in [-1.0, 1.0]:
		var high: float = 0.93 if side < 0.0 else 0.56
		work.pole(
			Vector3(side * (half.x + 0.03), -0.3, 0.0), Vector3(side * (half.x + 0.05), high, 0.0),
			0.035, 0.03, Vector2(-1, -1), false, SceneryMaterials.TIMBER, 5
		)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	for row: int in roundi(work.size.y / step):
		var last: float = half.x if row * step < 0.42 else -half.x + used
		var x: float = -half.x + (0.5 + 0.5 * (row % 2)) * step
		while x < last - step * 0.3:
			by.tint = Color.WHITE * by.rng.randf_range(0.6, 1.1)
			by.burn = work.burn * by.rng.randf_range(0.0, 0.8)
			by.box(
				Vector3(x, (row + 0.5) * step, by.rng.randf_range(-0.03, 0.03)),
				Vector3(step * by.rng.randf_range(0.8, 1.02), step * 0.98, work.size.z * 0.94),
				Basis(Vector3.BACK, by.rng.randf_range(-0.5, 0.5)), KitMesh.Cut.HEWN, true
			)
			_cut_ends(by, Vector3(x, (row + 0.5) * step, half.z * 0.94), step * 0.36)
			x += step


## Both ends of a split log, four-sided and paler than its bark.
static func _cut_ends(by: KitMesh, at: Vector3, wide: float) -> void:
	by.tint = CUT * by.rng.randf_range(0.75, 1.1)
	by.burn *= 0.3
	var turn: float = by.rng.randf() * TAU
	for side: float in [-1.0, 1.0]:
		var rim: PackedVector3Array = PackedVector3Array()
		for corner: int in 4:
			var angle: float = turn + corner * TAU / 4.0 * -side
			var out: float = wide * by.rng.randf_range(0.85, 1.2)
			rim.append(Vector3(at.x + cos(angle) * out, at.y + sin(angle) * out, at.z * side))
		by.quad(rim[0], rim[1], rim[2], rim[3])


## Two posts with a crossbar each. The line has parted: it hangs down one post
## and lies along the ground to the other.
static func _washing_line(work: KitWork) -> void:
	var half: float = work.size.x * 0.5 - 0.1
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(side * half, -0.4, 0.0), Vector3(side * (half + 0.03), work.size.y, 0.0), 0.1,
			0.1
		)
		work.beam(
			Vector3(side * half, work.size.y - 0.12, -work.size.z * 0.5),
			Vector3(side * half, work.size.y - 0.12, work.size.z * 0.5), 0.07, 0.06, Vector3.UP
		)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.tint = Color(0.7, 0.66, 0.6)
	var hung: float = half - 0.07
	by.tube(
		[
			Vector3(hung, work.size.y - 0.1, 0.05), Vector3(hung, 0.9, 0.08), Vector3(hung - 0.02, 0.05, 0.1),
			Vector3(half * 0.4, 0.02, 0.3), Vector3(-half * 0.3, 0.02, -0.2), Vector3(-half * 0.8, 0.02, 0.15),
		],
		[0.009, 0.009, 0.009, 0.009, 0.009, 0.009], 3
	)
