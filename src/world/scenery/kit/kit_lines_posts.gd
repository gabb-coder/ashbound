class_name KitLinesPosts
extends RefCounted
## The ropeway's towers of other builds than the usual one (KitLinesTowers): a
## bent of two posts with long shores, a single mast, and a pier of stone where
## that was at hand. The line runs along x, its ropes `size.y` up.

const MODULES: Dictionary[StringName, Vector3] = {
	&"line_bent": Vector3(6.2, 11.0, 3.2), &"line_mast": Vector3(4.4, 11.0, 4.4),
	&"line_pier": Vector3(2.6, 12.0, 2.6),
}
const RAISED: Array[StringName] = []


static func build(work: KitWork, module: StringName) -> void:
	var half: Vector2 = Vector2(work.size.x, work.size.z) * 0.5
	match module:
		&"line_bent": _bent(work, half)
		&"line_mast": _mast(work, half)
		&"line_pier":
			_stone_foot(work, half)
			KitLinesTowers.head(work, 0.5)


## Two round posts across the line, cross-braced, and a long shore to them
## from either side along it.
static func _bent(work: KitWork, half: Vector2) -> void:
	var high: float = work.size.y - 0.45
	var burnt: Vector2 = Vector2(work.burn * 0.8, work.burn * 0.3)
	var at: Callable = func(side: float, y: float) -> Vector3:
		return Vector3(0.0, y, side * lerpf(half.y, 0.62, y / high))
	for side: float in [-1.0, 1.0]:
		work.pole(at.call(side, -0.25), at.call(side, high), 0.2, 0.15, burnt)
		work.dressed(at.call(side, 0.1), Vector3(0.8, 0.86, 0.8))
		for way: float in [-1.0, 1.0]:
			work.beam(
				Vector3(way * half.x, -0.2, side * half.y * 0.9), at.call(side, high * 0.74), 0.2,
				0.2, Vector3.BACK, burnt
			)
	var tiers: PackedFloat32Array = [KitLinesTowers.LOWEST_LEDGE + 0.3, high * 0.62, high - 0.25]
	for tier: int in tiers.size():
		for off: float in [-0.2, 0.2]:
			work.beam(
				at.call(-1.0, tiers[tier]) + Vector3(off, 0.0, -0.25),
				at.call(1.0, tiers[tier]) + Vector3(off, 0.0, 0.25), 0.1, 0.22, Vector3.RIGHT
			)
		if tier > 0:
			for side: float in [-1.0, 1.0]:
				work.beam(
					at.call(side, tiers[tier - 1]) + Vector3(side * 0.12, 0.0, 0.0),
					at.call(-side, tiers[tier]) + Vector3(side * 0.12, 0.0, 0.0), 0.09, 0.17,
					Vector3.RIGHT
				)
	var out: Vector3 = Vector3.BACK * 0.36
	KitLinesTowers.ladder(work, at.call(1.0, 0.05) + out, at.call(1.0, high) + out)
	KitLinesTowers.head(work, 0.44)


## One great post built up of four, on a block of stone, held by four struts.
static func _mast(work: KitWork, half: Vector2) -> void:
	var high: float = work.size.y - 0.45
	work.dressed(Vector3(0.0, 0.15, 0.0), Vector3(1.4, 1.1, 1.4), Basis.IDENTITY, true)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var off: Vector3 = Vector3(corner.x, 0.0, corner.y) * 0.14
		work.beam(
			off + Vector3.UP * 0.6, off + Vector3.UP * high, 0.27, 0.27, Vector3.RIGHT,
			Vector2(work.burn * 0.7, work.burn * 0.3)
		)
		work.beam(
			Vector3(corner.x * half.x * 0.8, -0.25, corner.y * half.y * 0.8),
			Vector3(corner.x * 0.24, high * 0.68, corner.y * 0.24), 0.2, 0.2, Vector3.RIGHT
		)
	for y: float in [1.2, 0.34 * high + 0.6, high * 0.7, high - 0.05]:
		work.beam(
			Vector3(0.0, y, 0.0), Vector3(0.0, y + 0.14, 0.0), 0.64, 0.64, Vector3.RIGHT,
			Vector2(0.1, 0.1), true, true
		)
	KitLinesTowers.ladder(work, Vector3(0.0, 0.7, -0.42), Vector3(0.0, high, -0.42))
	KitLinesTowers.head(work, 0.76)


## Where stone was at hand: a tapered pier, and a short trestle on it.
static func _stone_foot(work: KitWork, half: Vector2) -> void:
	var pier: float = work.size.y * 0.48
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY) if work.is_drawn else null
	var courses: int = 3
	for course: int in courses:
		var from: float = -KitWork.FOUNDATION if course == 0 else pier * course / courses
		var to: float = pier * (course + 1) / courses
		var wide: float = 1.0 - course * 0.09
		var measure: Vector3 = Vector3(half.x * 2.0 * wide, to - from, half.y * 2.0 * wide)
		work.solid(Vector3(0.0, (from + to) * 0.5, 0.0), measure, KitWork.STONE)
		if work.is_drawn:
			by.tint = work.stone_tint * 0.92
			by.burn = work.burn * 0.15
			by.box(Vector3(0.0, (from + to) * 0.5, 0.0), measure)
	work.dressed(Vector3(0.0, pier + 0.09, 0.0), Vector3(half.x * 1.76, 0.2, half.y * 1.76))
	KitLinesTowers.trestle(work, half * 0.62, pier + 0.18, false)
