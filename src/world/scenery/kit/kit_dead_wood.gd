class_name KitDeadWood
extends RefCounted
## Burnt trees that lie, and what is left standing of felled ones.

const MODULES: Dictionary[StringName, Vector3] = {
	&"trunk_down": Vector3(6.4, 0.55, 0.5), &"limb_down": Vector3(3.6, 0.28, 0.9),
	&"root_plate": Vector3(1.9, 1.8, 0.7), &"stump": Vector3(0.6, 0.6, 0.6),
	&"stump_burnt": Vector3(0.55, 0.28, 0.55),
}
const RAISED: Array[StringName] = []
## Only their trunks are solid, not their limbs and roots.
const BRANCHED: Array[StringName] = [&"trunk_down", &"root_plate", &"stump", &"stump_burnt"]
## The earth a root plate holds, ring by ring: how far out (0 to 1), and how
## far before or behind its middle as a share of how thick it is.
const PLATE: Array[Vector2] = [
	Vector2(0.02, 0.36), Vector2(0.5, 0.33), Vector2(0.84, 0.2), Vector2(1.0, 0.0),
	Vector2(0.8, -0.2), Vector2(0.4, -0.3), Vector2(0.02, -0.34),
]
const PLATE_SIDES: int = 11
## How burnt a stump is from its hollow top down to its foot: one that the
## fire went over still has bark, and one that is hardly there any more none.
const CHARRED: PackedFloat32Array = [1.0, 0.85, 0.6, 0.45, 0.35]
const BURNT_DOWN: PackedFloat32Array = [1.0, 0.95, 0.9, 0.7, 0.6]


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"trunk_down": _trunk_down(work)
		&"limb_down":
			_limb(
				work, Vector3(-work.size.x * 0.5, 0.08, 0.0), Vector3(1.0, 0.02, 0.1), work.size.x,
				0.1, 3
			)
			work.reach(Vector3(0.0, 0.14, 0.0), work.size)
		&"root_plate": _root_plate(work)
		&"stump", &"stump_burnt": _stump(work)


static func _limb(
	work: KitWork, root: Vector3, way: Vector3, long: float, thick: float, twigs: int
) -> void:
	if work.is_drawn:
		var by: KitMesh = work.mesh(SceneryMaterials.BARK)
		var path: PackedVector3Array = [root]
		for step: int in 4:
			path.append(
				path[step] + (way.normalized() * long * 0.25) + Vector3(
					0.0, 0.0, by.rng.randf_range(-0.1, 0.1)
				)
			)
		by.tube(
			path, [thick, thick * 0.85, thick * 0.66, thick * 0.45, thick * 0.1], 6,
			[0.95, 0.8, 0.8, 0.9, 1.0]
		)
		for twig: int in twigs:
			var from: Vector3 = path[1 + twig % 3]
			var side: Vector3 = Vector3(0.7, 0.02, 0.7 if twig % 2 == 0 else -0.7)
			by.tube(
				[from, from + side * long * 0.09 + Vector3.UP * 0.04, from + side * long * 0.17],
				[thick * 0.5, thick * 0.36, thick * 0.1], 4, [0.9, 0.9, 1.0]
			)


## Fallen, half sunk, torn at its thick end; the stubs of limbs on it.
static func _trunk_down(work: KitWork) -> void:
	var half: float = work.size.x * 0.5
	var thick: float = work.size.y * 0.56
	work.solid(
		Vector3(-half * 0.2, work.size.y * 0.5 - 0.1, 0.0),
		Vector3(work.size.x * 0.78, work.size.y + 0.2, work.size.z * 0.86), KitWork.WOOD
	)
	work.reach(Vector3(0.0, 0.36, 0.0), Vector3(work.size.x + 0.4, 0.95, work.size.z * 1.8))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.BARK)
	var middle: float = work.size.y - thick
	by.tube(
		[
			Vector3(-half - 0.16, middle + 0.03, 0.02), Vector3(-half, middle, 0.0),
			Vector3(-half * 0.4, middle, 0.03), Vector3(half * 0.2, middle, -0.03),
			Vector3(half * 0.62, middle - 0.03, 0.02), Vector3(half, middle - 0.08, 0.05)
		],
		[thick * 0.2, thick * 0.98, thick * 1.0, thick * 0.94, thick * 0.74, thick * 0.3], 8,
		[1.0, 0.95, 0.7, 0.75, 0.9, 1.0]
	)
	for stub: int in 4:
		var x: float = lerpf(-half * 0.5, half * 0.8, stub / 3.0)
		var way: Vector3 = Vector3(
			0.5, by.rng.randf_range(0.0, 0.35), 0.8 if stub % 2 == 0 else -0.8
		).normalized()
		var from: Vector3 = Vector3(x, middle + 0.02, way.z * thick * 0.5)
		by.tube(
			[from, from + way * 0.3, from + way * by.rng.randf_range(0.4, 0.5)],
			[0.09, 0.065, 0.015], 5, [0.8, 0.9, 1.0]
		)
	KitGround.bank(
		work, Vector3(0.1, 0.0, work.size.z * 0.62), Vector3(work.size.x * 0.8, 0.2, 0.8)
	)


## The roots a tree took with it when it went over, seen on edge.
static func _root_plate(work: KitWork) -> void:
	work.solid(
		Vector3(0.0, work.size.y * 0.4, 0.0), Vector3(work.size.x * 0.62, work.size.y * 0.9, 0.42),
		KitWork.WOOD
	)
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), work.size * Vector3(1.25, 1.2, 1.5))
	if not work.is_drawn:
		return
	var earth: KitMesh = work.mesh(SceneryMaterials.ROCK)
	earth.tint = KitGround.TURF
	var rows: Array[PackedVector3Array] = []
	var rim: PackedFloat32Array = PackedFloat32Array()
	for corner: int in PLATE_SIDES:
		rim.append(earth.rng.randf_range(0.74, 1.12))
	# From the middle of its one face over the rim to the middle of the other:
	# how far out, and how far forward.
	for ring: Vector2 in PLATE:
		var row: PackedVector3Array = PackedVector3Array()
		for corner: int in PLATE_SIDES + 1:
			var angle: float = TAU * corner / PLATE_SIDES
			var out: float = ring.x * lerpf(1.0, rim[corner % PLATE_SIDES], ring.x) * 0.44
			var lump: float = 1.0 + 0.3 * sin(corner * 2.3 + ring.x * 5.0 + work.shape)
			row.append(
				Vector3(
					cos(angle) * out * work.size.x,
					maxf(0.42 + sin(angle) * out, -0.1) * work.size.y, ring.y * lump * work.size.z
				)
			)
		rows.append(row)
	earth.skin(rows)
	var by: KitMesh = work.mesh(SceneryMaterials.BARK)
	var middle: Vector3 = Vector3(0.0, work.size.y * 0.42, 0.05)
	for root: int in 13:
		var angle: float = TAU * root / 13.0 + by.rng.randf_range(-0.15, 0.15)
		var way: Vector3 = Vector3(cos(angle), sin(angle), by.rng.randf_range(-0.25, 0.25))
		if way.y < -0.55:
			continue
		KitSnags.limb_on(
			by, middle + way * 0.12, way, work.size.y * by.rng.randf_range(0.36, 0.62), 0.085, 1
		)


static func _stump(work: KitWork) -> void:
	var out: float = work.size.x * 0.5
	work.solid(
		Vector3(0.0, work.size.y * 0.5 - 0.12, 0.0),
		Vector3(out * 1.6, work.size.y + 0.18, out * 1.6), KitWork.WOOD
	)
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), work.size * Vector3(2.8, 1.0, 2.8))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.BARK)
	var rows: Array[PackedVector3Array] = [
		PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array(),
		PackedVector3Array()
	]
	for corner: int in 10:
		var angle: float = TAU * corner / 9.0
		var way: Vector3 = Vector3(sin(angle), 0.0, cos(angle))
		var torn: float = 0.86 + 0.14 * sin(corner % 9 * 2.7 + work.shape)
		rows[0].append(Vector3.UP * work.size.y * 0.62)
		rows[1].append(way * out * 0.74 + Vector3.UP * work.size.y * torn)
		rows[2].append(way * out * 0.95 + Vector3.UP * work.size.y * torn * 0.94)
		rows[3].append(way * out * 1.02 + Vector3.UP * work.size.y * 0.35)
		rows[4].append(way * out * 1.4 - Vector3.UP * 0.2)
	by.skin(rows, false, BURNT_DOWN if work.module == &"stump_burnt" else CHARRED)
	KitSnags.roots(by, minf(out * 0.7, work.size.y * 0.26))
