class_name KitPeat
extends RefCounted
## Turf cut for burning: the face it was cut from, turves stacked to dry, and
## stacks that have gone over.

const MODULES: Dictionary[StringName, Vector3] = {
	&"peat_stack": Vector3(2.1, 0.9, 0.9), &"peat_strewn": Vector3(2.0, 0.24, 1.4),
	&"peat_face": Vector3(6.0, 1.0, 1.6),
}
const RAISED: Array[StringName] = []
## Loose slopes: what is solid of them keeps within their round sides.
const SOFT: Array[StringName] = [&"peat_face"]


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"peat_stack": _peat_stack(work)
		&"peat_strewn": _peat_strewn(work)
		&"peat_face": _peat_face(work)


## Turves set up to dry, on edge below and flat on top, never collected.
static func _peat_stack(work: KitWork) -> void:
	work.solid(
		Vector3(0.0, (work.size.y - 0.3) * 0.5, 0.0),
		Vector3(work.size.x * 0.92, work.size.y + 0.2, work.size.z * 0.86), KitWork.DIRT
	)
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), work.size + Vector3(0.16, 0.12, 0.16))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.ROCK)
	var tall: float = 0.18
	var rows: int = maxi(roundi(work.size.y / tall), 1)
	for row: int in rows:
		var share: float = float(row) / rows
		var long: float = work.size.x * lerpf(1.0, 0.8, share)
		var deep: float = work.size.z * lerpf(1.0, 0.72, share)
		var x: float = -long * 0.5
		while x < long * 0.5 - 0.1:
			var wide: float = minf(by.rng.randf_range(0.26, 0.42), long * 0.5 - x)
			by.tint = KitGround.PEAT * by.rng.randf_range(0.5, 1.0)
			by.burn = by.rng.randf_range(0.0, 0.5)
			for side: float in [-1.0, 1.0]:
				by.box(
					Vector3(
						x + wide * 0.5, (row + 0.5) * work.size.y / rows,
						side * (deep * 0.25 + by.rng.randf_range(-0.01, 0.03))
					),
					Vector3(wide * 0.95, work.size.y / rows * 0.94, deep * 0.5),
					Basis(Vector3.UP, by.rng.randf_range(-0.08, 0.08)), KitMesh.Cut.HEWN
				)
			x += wide


static func _peat_strewn(work: KitWork) -> void:
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), work.size)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.ROCK)
	KitGround.bank(work, Vector3.ZERO, work.size * Vector3(1.0, 0.4, 1.0))
	for index: int in roundi(work.size.x * work.size.z * 5.0):
		by.tint = KitGround.PEAT * by.rng.randf_range(0.5, 1.0)
		by.burn = by.rng.randf_range(0.0, 0.6)
		by.box(
			Vector3(
				by.rng.randf_range(-0.42, 0.42) * work.size.x, by.rng.randf_range(0.04, 0.1),
				by.rng.randf_range(-0.4, 0.4) * work.size.z
			),
			Vector3(0.36, 0.13, 0.17),
			Basis.from_euler(
				Vector3(
					by.rng.randf_range(-0.2, 0.2), by.rng.randf() * TAU,
					by.rng.randf_range(-0.2, 0.2)
				)
			),
			KitMesh.Cut.HEWN
		)


## Where turf was cut away: a black wall with the marks of the spade, seen
## from +z, and the turf on its brow running back into the slope behind.
static func _peat_face(work: KitWork) -> void:
	var high: float = work.size.y
	var brow: float = work.size.z * 0.42
	work.solid(
		Vector3(0.0, (high - 0.36) * 0.5, work.size.z * 0.5 - brow * 0.5 - 0.06),
		Vector3(work.size.x * 0.96, high + 0.24, brow), KitWork.DIRT
	)
	work.reach(Vector3(0.0, high * 0.5, 0.0), work.size + Vector3(0.2, 0.2, 0.2))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.ROCK)
	var x: float = -work.size.x * 0.5
	var face: float = work.size.z * 0.5
	while x < work.size.x * 0.5 - 0.05:
		var wide: float = minf(by.rng.randf_range(0.3, 0.44), work.size.x * 0.5 - x)
		var end: float = smoothstep(
			0.0, 0.9, minf(x + wide * 0.5 + work.size.x * 0.5, work.size.x * 0.5 - x - wide * 0.5)
		)
		by.tint = KitGround.PEAT * by.rng.randf_range(0.34, 0.6)
		by.burn = by.rng.randf_range(0.2, 0.5)
		by.ash = 0.1
		var top: float = high * lerpf(0.5, 1.0, end) - 0.1
		by.box(
			Vector3(
				x + wide * 0.5, (top - 0.4) * 0.5,
				face - brow * 0.5 - 0.05 + by.rng.randf_range(-0.03, 0.03)
			),
			Vector3(wide * 0.985, top + 0.4, brow),
			Basis(Vector3.RIGHT, by.rng.randf_range(-0.03, 0.05)), KitMesh.Cut.WORN
		)
		by.ash = work.ash
		by.tint = KitGround.TURF * by.rng.randf_range(0.7, 0.9)
		by.box(
			Vector3(x + wide * 0.5, top + 0.04, face - brow * 0.5 - 0.03),
			Vector3(wide * 1.05, 0.13, brow + 0.08),
			Basis(Vector3.BACK, by.rng.randf_range(-0.06, 0.06)), KitMesh.Cut.HEWN
		)
		x += wide
	by.tint = KitGround.TURF
	var rows: Array[PackedVector3Array] = [
		PackedVector3Array(), PackedVector3Array(), PackedVector3Array()
	]
	for column: int in 7:
		var at: float = (0.5 - column / 6.0) * work.size.x
		var end: float = lerpf(0.4, 1.0, smoothstep(0.0, 1.0, minf(column, 6 - column)))
		rows[0].append(Vector3(at, high * end - 0.05, face - brow))
		rows[1].append(Vector3(at, high * end * 0.55, face - brow - work.size.z * 0.28))
		rows[2].append(Vector3(at, -0.3, -work.size.z * 0.5))
	by.skin(rows)
