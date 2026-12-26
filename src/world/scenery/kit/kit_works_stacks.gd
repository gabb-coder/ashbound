class_name KitWorksStacks
extends RefCounted
## What the works yard had ready to go, higher than a man: sawn blocks three
## courses up, crates, a length of a stack that came down whole. Each is one
## box, as high as nobody climbs; what may be got onto is no higher than an
## animal reaches.

const MODULES: Dictionary[StringName, Vector3] = {
	&"stack_high": Vector3(3.4, 2.9, 1.7), &"crates_high": Vector3(2.9, 2.9, 1.9),
	&"barrels_lying": Vector3(2.1, 0.62, 0.95),
	&"tower_section": Vector3(4.4, 4.6, 2.95),
}
const COURSES: int = 3
const BEARER: float = 0.08
const CRATE: float = 0.95


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"stack_high": _stack(work)
		&"crates_high": _crates(work)
		&"barrels_lying": _barrels(work)
		&"tower_section": _section(work)


## Sawn blocks, a course the long way and one across, on bearers. The newest
## are the palest.
static func _stack(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.solid(Vector3.UP * size.y * 0.5, size, KitWork.STONE)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.16)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	var tall: float = size.y / COURSES
	for course: int in COURSES:
		for x: float in [-0.32, 0.0, 0.32]:
			by = work.mesh(SceneryMaterials.TIMBER)
			by.tint = Color.WHITE * by.rng.randf_range(0.5, 0.9)
			by.box(
				Vector3(x * size.x, course * tall + BEARER * 0.5, 0.0),
				Vector3(0.12, BEARER, size.z - 0.04), Basis.IDENTITY, KitMesh.Cut.WORN
			)
		by = work.mesh(KitWorksStone.STONE)
		var rows: int = 2 if (course + work.shape) % 2 == 0 else 1
		var ends: PackedFloat32Array = KitWorksStone.cuts(
			by.rng, -size.x * 0.5, size.x * 0.5, 1.75 if rows == 2 else 1.15
		)
		for row: int in rows:
			for stone: int in ends.size() - 1:
				var is_new: bool = by.rng.randf() < 0.3
				by = work.mesh(KitWork.DRESSED if is_new else KitWorksStone.STONE)
				if is_new:
					by.tint = KitWorksTram.FRESH * by.rng.randf_range(0.6, 0.92)
				else:
					KitWorksStone.colour(work, by, 0.62, work.soot(float(course) / COURSES))
				KitWorksStone.block(by, Transform3D(
					Basis(Vector3.UP, by.rng.randf_range(-0.014, 0.014)), Vector3(
						(ends[stone] + ends[stone + 1]) * 0.5,
						course * tall + (tall + BEARER) * 0.5,
						((row + 0.5) / rows - 0.5) * size.z + by.rng.randf_range(-0.025, 0.025)
					)
				), Vector3(ends[stone + 1] - ends[stone] - 0.05, tall - BEARER, size.z / rows - 0.05),
				by.rng.randf() < 0.3)


## Boxes for finished work, three high, each with its battens and a slat
## across. They stood too close to burn well.
static func _crates(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.solid(Vector3.UP * size.y * 0.5, size, KitWork.WOOD)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.16)
	if not work.is_drawn:
		return
	var many: Vector3i = Vector3i((size / CRATE).round())
	var one: Vector3 = size / Vector3(many)
	for index: int in many.x * many.y * many.z:
		var cell: Vector3i = Vector3i(
			index % many.x, index / (many.x * many.z), index / many.x % many.z
		)
		var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
		var at: Vector3 = (Vector3(cell) + Vector3.ONE * 0.5) * one - Vector3(size.x, 0.0, size.z) * 0.5
		var turn: Basis = Basis(Vector3.UP, by.rng.randf_range(-0.025, 0.025))
		var tone: Color = Color.WHITE * by.rng.randf_range(0.62, 1.0)
		by.tint = tone * 0.72
		by.burn = work.burn * by.rng.randf_range(0.0, 1.0)
		by.box(at, one - Vector3(0.09, 0.02, 0.09), turn, KitMesh.Cut.SHARP)
		by.tint = tone
		for side: float in [-1.0, 1.0]:
			if (cell.z == 0) != (side < 0.0) and many.z > 1:
				continue
			for y: float in [-0.4, 0.0, 0.4]:
				by.box(
					at + turn * Vector3(0.0, y * one.y, side * (one.z * 0.5 - 0.03)),
					Vector3(one.x - 0.05, 0.13, 0.04), turn, KitMesh.Cut.WORN, false,
					KitPhoto.board(by.rng, 0.13, one.x)
				)
			by.box(
				at + turn * Vector3(0.0, 0.0, side * (one.z * 0.5 - 0.005)),
				Vector3(0.11, one.y * 1.12, 0.03), turn * Basis(Vector3.BACK, 0.72), KitMesh.Cut.WORN
			)
		for side: float in [-1.0, 1.0]:
			if cell.x != (0 if side < 0.0 else many.x - 1):
				continue
			for z: float in [-0.42, 0.42]:
				by.box(
					at + turn * Vector3(side * (one.x * 0.5 - 0.03), 0.0, z * one.z),
					Vector3(0.04, one.y - 0.04, 0.11), turn, KitMesh.Cut.WORN
				)


## Three on their sides between chocks.
static func _barrels(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.solid(Vector3.UP * size.y * 0.5, size, KitWork.WOOD)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.16)
	if not work.is_drawn:
		return
	var out: float = size.y * 0.5
	for index: int in 3:
		var x: float = (index - 1) * (size.x - size.y) * 0.5
		var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
		by.tint = Color.WHITE * by.rng.randf_range(0.6, 0.95)
		by.burn = work.burn * by.rng.randf()
		var path: PackedVector3Array = PackedVector3Array()
		var radii: PackedFloat32Array = PackedFloat32Array()
		for step: Vector2 in [
			Vector2(-0.495, 0.05), Vector2(-0.49, 0.72), Vector2(-0.5, 0.8), Vector2(-0.2, 0.97),
			Vector2(0.2, 0.97), Vector2(0.5, 0.8), Vector2(0.49, 0.72), Vector2(0.495, 0.05),
		]:
			path.append(Vector3(x, out, step.x * size.z))
			radii.append(step.y * out)
		by.tube(path, radii, 12)
		for z: float in [-0.36, -0.16, 0.16, 0.36]:
			work.pole(
				Vector3(x, out, z * size.z - 0.02), Vector3(x, out, z * size.z + 0.02),
				out * (1.0 if absf(z) < 0.2 else 0.93), out * (1.0 if absf(z) < 0.2 else 0.93),
				Vector2.ZERO, false, SceneryMaterials.IRON, 12
			)


## Some courses of a stack that fell as one and never came apart: solid, and
## faced as the stacks are. Put down on its side (tilt_deg).
static func _section(work: KitWork) -> void:
	KitWorksTowers.build(work, &"stone_tower")
	var size: Vector3 = work.size
	work.plains.clear()
	work.solid(Vector3.UP * size.y * 0.5, size, KitWork.STONE)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	for end: float in [0.0, 1.0]:
		by.tint = work.stone_tint * 0.42
		by.burn = work.burn * 0.4
		by.box(
			Vector3.UP * (0.12 + end * (size.y - 0.24)), Vector3(size.x, 0.2, size.z) * 0.98,
			Basis.IDENTITY, KitMesh.Cut.SHARP, true
		)
		for stone: int in 4:
			KitWorksStone.colour(work, by, 0.5, work.soot(end))
			KitWorksStone.block(by, Transform3D(
				Basis(Vector3.UP, by.rng.randf_range(-0.05, 0.05)), Vector3(
					(stone % 2 - 0.5) * size.x * 0.47, 0.1 + end * (size.y - 0.2),
					(floori(stone * 0.5) - 0.5) * size.z * 0.47
				)
			), Vector3(size.x * 0.44, by.rng.randf_range(0.14, 0.34), size.z * 0.44))
