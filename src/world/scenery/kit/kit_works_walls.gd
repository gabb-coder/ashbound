class_name KitWorksWalls
extends RefCounted
## The works yard's boundary: a wall of great stones on a plinth, stiffened by
## shallow piers, capped, and broken down to its lower courses in places.

const MODULES: Dictionary[StringName, Vector3] = {
	&"yard_wall": Vector3(6.0, 2.8, 0.6), &"yard_wall_broken": Vector3(6.0, 0.9, 0.6),
	&"buttress": Vector3(0.9, 2.8, 0.9),
}

const COURSE: Vector2 = Vector2(0.62, 0.96)
const LONG: float = 2.3
## The far side is looked at from outside alone, and coarser.
const LONG_BEHIND: float = 3.6
const PROUD: Vector2 = Vector2(0.008, 0.04)
## Share of the stones whose edges have weathered away to nothing.
const WORN_FLUSH: float = 0.8
## The wall stands on a wider course, and is stiffened every so far, m.
const PLINTH: float = 0.34
const PIERS: float = 6.0
const PIER_WIDE: float = 0.7
const PIER_OUT: float = 0.09
const COPING: Vector2 = Vector2(1.5, 0.13)
const COPING_OUT: float = 0.06
## The core is this much thinner than what is solid, m.
const CORE_IN: float = 0.05


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"yard_wall": _wall(work, true)
		&"yard_wall_broken": _wall(work, false)
		&"buttress": _buttress(work)


static func _wall(work: KitWork, is_whole: bool) -> void:
	var size: Vector3 = work.size
	var down: float = KitWork.FOUNDATION
	work.solid(Vector3.UP * (size.y - down) * 0.5, size + Vector3.UP * down, KitWork.STONE)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3(0.12, 0.12, 0.24))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	by.tint = Color.WHITE * 0.2
	var core: Vector3 = Vector3(size.x - CORE_IN * 2.0, size.y - 0.06, size.z - CORE_IN * 2.0)
	by.box(Vector3.UP * core.y * 0.5, core, Basis.IDENTITY, KitMesh.Cut.SHARP)
	# Both faces have their courses at one height, so that ends match.
	var heights: PackedFloat32Array = [-0.25, PLINTH]
	while heights[-1] < size.y - 0.06:
		var next: float = heights[-1] + by.rng.randf_range(COURSE.x, COURSE.y)
		heights.append(size.y - 0.02 if size.y - next < COURSE.x * 0.6 else next)
	for index: int in 4:
		var face: Transform3D = KitWorksTowers.side(
			size - Vector3(CORE_IN, 0.0, CORE_IN) * 0.6, index
		)
		var half: float = (size.x if index % 2 == 0 else size.z) * 0.5
		for course: int in heights.size() - 1:
			var ends: PackedFloat32Array = KitWorksStone.cuts(
				by.rng, -half, half, LONG_BEHIND if index == 2 else LONG
			)
			for stone: int in ends.size() - 1:
				var is_top: bool = course == heights.size() - 2
				if is_top and not is_whole and by.rng.randf() < 0.5:
					continue
				KitWorksStone.colour(work, by, 0.58, work.soot(heights[course + 1] / size.y))
				var proud: float = CORE_IN * 0.3 + (
					0.075 if course == 0 else by.rng.randf_range(PROUD.x, PROUD.y)
				)
				var from: Vector2 = Vector2(ends[stone], heights[course])
				var to: Vector2 = Vector2(ends[stone + 1], heights[course + 1])
				if index == 2 or (course > 0 and by.rng.randf() < WORN_FLUSH):
					KitWorksStone.plain(by, face, from, to, proud)
				else:
					KitWorksStone.square(
						by, face, from, to, proud, false, KitWorksStone.JOINT * 0.7
					)
	if is_whole:
		_piers(work, by)
		_coping(work, by)
	else:
		_torn_top(work, by)


## Shallow piers against the inner face, taller stones than the rest.
static func _piers(work: KitWork, by: KitMesh) -> void:
	var size: Vector3 = work.size
	var count: int = maxi(roundi(size.x / PIERS), 1)
	var face: Transform3D = KitWorksTowers.side(size, 0)
	for number: int in count:
		var x: float = ((number + 0.5) / count - 0.5) * size.x
		var y: float = -0.2
		while y < size.y - 0.3:
			var top: float = minf(y + by.rng.randf_range(0.5, 0.95), size.y - 0.12)
			KitWorksStone.colour(work, by, 0.7, work.soot(top / size.y))
			KitWorksStone.square(
				by, face, Vector2(x - PIER_WIDE * 0.5, y), Vector2(x + PIER_WIDE * 0.5, top),
				PIER_OUT, false, 0.006
			)
			y = top


## Weathered slabs along the top, one or two of them gone.
static func _coping(work: KitWork, by: KitMesh) -> void:
	var size: Vector3 = work.size
	var ends: PackedFloat32Array = KitWorksStone.cuts(
		by.rng, -size.x * 0.5 - 0.02, size.x * 0.5 + 0.02, COPING.x
	)
	for index: int in ends.size() - 1:
		if by.rng.randf() < 0.12:
			continue
		KitWorksStone.colour(work, by, 0.72, work.soot(0.8))
		by.box(
			Vector3((ends[index] + ends[index + 1]) * 0.5, size.y - 0.01, 0.0),
			Vector3(ends[index + 1] - ends[index] - 0.02, COPING.y, size.z + COPING_OUT * 2.0),
			Basis.from_euler(Vector3(
				0.0, by.rng.randf_range(-0.012, 0.012), by.rng.randf_range(-0.008, 0.008)
			)), KitMesh.Cut.WORN, true
		)


## Where it broke off: what is left of the next course lies on it.
static func _torn_top(work: KitWork, by: KitMesh) -> void:
	var size: Vector3 = work.size
	for index: int in roundi(size.x * 1.4):
		KitWorksStone.colour(work, by, 0.5, work.soot(0.6))
		var measure: Vector3 = Vector3(
			by.rng.randf_range(0.2, 0.5), by.rng.randf_range(0.05, 0.1), by.rng.randf_range(
				0.18, 0.4
			)
		)
		by.box(
			Vector3(
				by.rng.randf_range(-0.5, 0.5) * maxf(size.x - 0.6, 0.0), size.y - 0.01,
				by.rng.randf_range(-0.08, 0.08)
			),
			measure, Basis(Vector3.UP, by.rng.randf_range(-0.45, 0.45)), KitMesh.Cut.HEWN
		)


## A stay against a wall, battered: its courses step back as they go up.
static func _buttress(work: KitWork) -> void:
	var size: Vector3 = work.size
	var down: float = 0.4
	work.solid(Vector3.UP * (size.y - down) * 0.5, size + Vector3.UP * down, KitWork.STONE)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.2)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	var y: float = -0.3
	while y < size.y - 0.05:
		var high: float = by.rng.randf_range(0.42, 0.66)
		if size.y - y - high < 0.25:
			high = size.y - y
		var in_by: float = lerpf(-0.09, 0.09, clampf(y / size.y, 0.0, 1.0))
		KitWorksStone.colour(work, by, 0.62, work.soot(y / size.y))
		by.box(
			Vector3(0.0, y + high * 0.5, -in_by * 0.5), Vector3(
				size.x, high - 0.015, size.z - in_by
			),
			Basis.IDENTITY, KitMesh.Cut.WORN
		)
		y += high
