class_name KitWorksFaces
extends RefCounted
## The low things of the level that are walked on or shot at: steps, kerb and
## ramp of worn stone, the planks and the plate a round is tried on. They are
## solid already; here is what they are faced with, a few centimetres thick.

const MODULES: Dictionary[StringName, Vector3] = {
	&"slab_faced": Vector3(3.0, 1.0, 3.0), &"planks_faced": Vector3(3.0, 1.2, 0.12),
	&"plate_faced": Vector3(1.2, 1.6, 0.04), &"works_wall": Vector3(6.0, 3.0, 1.0),
}
const RAISED: Array[StringName] = [
	&"slab_faced", &"planks_faced", &"plate_faced", &"works_wall",
]

const LONG: float = 1.7
const FLAG_LONG: float = 1.45
const FLAG_PROUD: Vector2 = Vector2(0.012, 0.028)
const PLANK: float = 0.24
## The high wall is of smaller stuff, m.
const WALL_COURSE: Vector2 = Vector2(0.3, 0.46)
const WALL_LONG: float = 1.0
const COPING: Vector3 = Vector3(1.25, 0.1, 0.075)
## Holes that held the scaffold's poles: how far apart, m, and how wide.
const PUTLOGS: float = 2.4
const PUTLOG: float = 0.17
## Close joints, filled with mortar: half as wide as this, m, and no slope of a
## stone goes in under the face, or a chipped corner would be a black hole.
const JOINT: float = 0.005
const SUNK: float = 0.002


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"slab_faced": _slab(work)
		&"planks_faced": _planks(work)
		&"plate_faced": _plate(work)
		&"works_wall": _wall(work)


## A box of the level faced all round, flags on its top.
static func _slab(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3(0.12, 0.1, 0.12))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	var rows: int = maxi(roundi(size.y / 0.5), 1)
	for index: int in 4:
		var face: Transform3D = KitWorksTowers.side(size, index)
		var half: float = (size.x if index % 2 == 0 else size.z) * 0.5
		for row: int in rows:
			var ends: PackedFloat32Array = KitWorksStone.cuts(
				by.rng, -half - 0.02, half + 0.02, LONG
			)
			for stone: int in ends.size() - 1:
				KitWorksStone.colour(work, by, 0.6)
				KitWorksStone.square(
					by, face, Vector2(ends[stone], size.y * row / rows),
					Vector2(ends[stone + 1], size.y * (row + 1) / rows),
					by.rng.randf_range(0.02, 0.045), by.rng.randf() < 0.3, JOINT, SUNK
				)
	var top: Transform3D = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.UP * size.y)
	var deep: PackedFloat32Array = KitWorksStone.cuts(
		by.rng, -size.z * 0.5 - 0.03, size.z * 0.5 + 0.03, 1.0
	)
	for row: int in deep.size() - 1:
		var ends: PackedFloat32Array = KitWorksStone.cuts(
			by.rng, -size.x * 0.5 - 0.03, size.x * 0.5 + 0.03, FLAG_LONG
		)
		for stone: int in ends.size() - 1:
			KitWorksStone.colour(work, by, 0.68)
			KitWorksStone.square(
				by, top, Vector2(ends[stone], deep[row]), Vector2(ends[stone + 1], deep[row + 1]),
				by.rng.randf_range(FLAG_PROUD.x, FLAG_PROUD.y), false, JOINT, SUNK
			)


## Upright boards against either side, ledges across them, two of them split.
static func _planks(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3(0.08, 0.12, 0.16))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	var count: int = roundi(size.x / PLANK)
	for index: int in count:
		var wide: float = size.x / count
		var over: float = by.rng.randf_range(-0.01, 0.055)
		by.tint = Color.WHITE * by.rng.randf_range(0.6, 0.95)
		var measure: Vector3 = Vector3(
			wide - 0.012, size.y + over, size.z + by.rng.randf_range(0.02, 0.05)
		)
		by.box(
			Vector3((index + 0.5) * wide - size.x * 0.5, measure.y * 0.5, 0.0), measure,
			Basis(Vector3.BACK, by.rng.randf_range(-0.004, 0.004)), KitMesh.Cut.WORN, false,
			KitPhoto.board(by.rng, wide, size.y)
		)
	for y: float in [0.22, 0.82]:
		by.tint = Color.WHITE * by.rng.randf_range(0.5, 0.7)
		by.box(
			Vector3(0.0, y * size.y, 0.0), Vector3(size.x + 0.04, 0.15, size.z + 0.13),
			Basis(Vector3.BACK, 0.01), KitMesh.Cut.WORN, true, KitPhoto.board(by.rng, 0.15, size.x)
		)


## A frame of bar iron round it, and its rivets.
static func _plate(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3(0.06, 0.06, 0.08))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.IRON)
	by.tint = Color.WHITE * 0.55
	var bar: float = 0.07
	for way: float in [-1.0, 1.0]:
		by.box(
			Vector3(way * (size.x - bar) * 0.5, size.y * 0.5, 0.0), Vector3(
				bar + 0.02, size.y + 0.02, size.z + 0.03
			),
			Basis.IDENTITY, KitMesh.Cut.WORN, true
		)
		by.box(
			Vector3(0.0, size.y * 0.5 + way * (size.y - bar) * 0.5, 0.0), Vector3(
				size.x, bar, size.z + 0.024
			),
			Basis.IDENTITY, KitMesh.Cut.WORN, true
		)
		for number: int in 6:
			by.box(
				Vector3(way * (size.x - bar) * 0.5, (number + 0.5) / 6.0 * size.y, 0.0),
				Vector3(
					0.028, 0.028, size.z + 0.05
				), Basis(Vector3.BACK, 0.6), KitMesh.Cut.WORN, true
			)


## Squared stones in low courses, holes where the scaffold was, a coping that
## is gone toward one end.
static func _wall(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3(0.24, 0.22, 0.24))
	work.plains.append(ScenerySolid.make(
		Transform3D(Basis.IDENTITY, Vector3.UP * size.y * 0.5), size * 0.5, KitWork.STONE
	))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	for index: int in 4:
		_wall_side(work, by, KitWorksTowers.side(size, index), (
			size.x if index % 2 == 0 else size.z
		) * 0.5 + (0.03 if index % 2 == 1 else 0.0))
	var bare_from: float = size.x * (0.5 - 0.13)
	var ends: PackedFloat32Array = KitWorksStone.cuts(
		by.rng, -size.x * 0.5 - 0.06, bare_from, COPING.x
	)
	for index: int in ends.size() - 1:
		KitWorksStone.colour(work, by, 0.72, work.soot(0.7))
		KitWorksStone.block(
			by, Transform3D(
				Basis(Vector3.UP, by.rng.randf_range(-0.012, 0.012)),
				Vector3(
					(ends[index] + ends[index + 1]) * 0.5, size.y + 0.03,
					by.rng.randf_range(-0.015, 0.015)
				)
			),
			Vector3(ends[index + 1] - ends[index] - 0.02, COPING.y * 1.3, size.z + COPING.z * 2.0)
		)


static func _wall_side(work: KitWork, by: KitMesh, face: Transform3D, half: float) -> void:
	var high: float = work.size.y
	var y: float = -0.25
	var course: int = 0
	while y < high - 0.04:
		var top: float = minf(y + by.rng.randf_range(WALL_COURSE.x, WALL_COURSE.y), high)
		if high - top < WALL_COURSE.x * 0.6:
			top = high
		var ends: PackedFloat32Array = KitWorksStone.cuts(by.rng, -half, half, WALL_LONG)
		var has_holes: bool = course == 4
		for index: int in ends.size() - 1:
			var from: float = ends[index]
			if has_holes and absf(fposmod(from + half, PUTLOGS) - PUTLOGS * 0.5) < WALL_LONG * 0.5:
				from += PUTLOG
			# The torn end has lost the faces of its topmost stones.
			if top > high * 0.78 and from > half * 0.82 and by.rng.randf() < 0.6:
				KitWorksStone.colour_behind(work, by, 0.8, work.soot(top / high))
				KitWorksStone.square(
					by, face, Vector2(from, y), Vector2(ends[index + 1], top),
					KitWorksStone.LEAST_PROUD, true, JOINT, SUNK
				)
				continue
			KitWorksStone.colour(work, by, 0.55, work.soot(top / high))
			KitWorksStone.square(
				by, face, Vector2(from, y), Vector2(ends[index + 1], top),
				by.rng.randf_range(0.015, 0.05), by.rng.randf() < 0.12, JOINT, SUNK
			)
		y = top
		course += 1
