class_name KitMasonry
extends RefCounted
## Mortared walls, made to measure (length, height,
## thickness), so that a building is put together out of a few of them. The
## photo carries the stones of a face; every edge that stands against the sky
## or the light is stones of its own.

## Name and size when none is asked for, m.
const MODULES: Dictionary[StringName, Vector3] = {
	&"wall": Vector3(4.0, 2.4, 0.6), &"wall_coped": Vector3(4.0, 2.4, 0.6),
	&"wall_broken": Vector3(4.0, 0.9, 0.6), &"wall_ragged": Vector3(4.0, 2.4, 0.6),
	&"wall_raked": Vector3(4.0, 2.4, 0.6), &"wall_stump": Vector3(3.0, 0.9, 0.6),
	&"wall_over": Vector3(2.0, 1.0, 0.6),
}
const RAISED: Array[StringName] = [&"wall_over"]

## How the top of a wall is finished.
enum Head { LEVEL, COPED, BROKEN }

## The faces are cut into pieces of about this, m, so that soot can fade.
const PIECE: Vector2 = Vector2(1.5, 1.3)
const COURSE: float = 0.3
## How far stones reach past the face of a wall, m.
const PROUD: float = 0.025
const COPING: float = 0.11


static func build(work: KitWork, module: StringName) -> void:
	var long: float = work.size.x
	var high: float = work.size.y
	var whole: Array[Vector3] = [Vector3(-long * 0.5, long * 0.5, high)]
	match module:
		&"wall": wall(work, whole, Head.LEVEL)
		&"wall_coped": wall(work, whole, Head.COPED)
		&"wall_broken": wall(work, whole, Head.BROKEN)
		&"wall_over": wall(work, whole, Head.LEVEL)
		&"wall_ragged": wall(work, whole, Head.LEVEL, Vector2(0.0, 1.0))
		&"wall_stump": wall(work, whole, Head.BROKEN, Vector2.ONE)
		&"wall_raked": wall(work, _raked(work), Head.BROKEN, Vector2(0.0, 1.0))


## A wall in one or more `steps` (from x, to x, height). `torn`: how ragged
## its two ends are.
static func wall(
	work: KitWork, steps: Array[Vector3], head: Head, torn: Vector2 = Vector2.ZERO
) -> void:
	var thick: float = work.size.z
	var foot: float = 0.0 if work.is_raised else -KitWork.FOUNDATION
	for index: int in steps.size():
		var step: Vector3 = steps[index]
		var from: float = step.x + (0.03 * torn.x if index == 0 else 0.0)
		var to: float = step.y - (0.03 * torn.y if index == steps.size() - 1 else 0.0)
		work.solid(
			Vector3((from + to) * 0.5, (step.z + foot) * 0.5, 0.0),
			Vector3(to - from, step.z - foot, thick), KitWork.STONE
		)
		work.reach(
			Vector3((step.x + step.y) * 0.5, step.z * 0.5, 0.0),
			Vector3(step.y - step.x, step.z, thick) + Vector3(0.12, 0.2, 0.14)
		)
		if not work.is_drawn:
			continue
		var before: float = steps[index - 1].z if index > 0 else foot
		var after: float = steps[index + 1].z if index < steps.size() - 1 else foot
		_faces(work, from, to, Vector2(foot, step.z), Vector2(before, after))
		_head(work, from, to, step.z, head)
		if torn.x > 0.0 and index == 0:
			_teeth(work, from, -1.0, step.z)
		if torn.y > 0.0 and index == steps.size() - 1:
			_teeth(work, to, 1.0, step.z)


## Down from its full height at one end to a stump at the other, a few courses
## at a time.
static func _raked(work: KitWork) -> Array[Vector3]:
	var steps: Array[Vector3] = []
	var long: float = work.size.x
	var last: float = maxf(work.size.y * 0.38, 0.6)
	var count: int = clampi(roundi((work.size.y - last) / 0.4), 1, 6)
	var at: float = -long * 0.5
	for index: int in count + 1:
		var left: float = long * 0.5 - at
		var wide: float = left
		if index < count:
			wide = left / (count + 1 - index) * work.rng.randf_range(0.7, 1.35)
		var top: float = lerpf(work.size.y, last, float(index) / count)
		steps.append(
			Vector3(at, at + wide, top + (work.rng.randf_range(-0.1, 0.1) if index > 0 else 0.0))
		)
		at += wide
	return steps


## The upright faces from `from` to `to`; the ends only where what stands next
## is lower (`beside`).
static func _faces(
	work: KitWork, from: float, to: float, heights: Vector2, beside: Vector2
) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	by.ash = 0.0
	by.tint = work.stone_tint * 0.9
	var half: float = work.size.z * 0.5
	var top: float = heights.y - 0.06
	var floor_y: float = maxf(heights.x, -KitWork.FOUNDATION)
	var columns: int = maxi(roundi((to - from) / PIECE.x), 1)
	var rows: int = maxi(roundi((top - floor_y) / PIECE.y), 1)
	var uv: Vector2 = Vector2(by.rng.randf(), by.rng.randf()) * 3.0
	for column: int in columns:
		var x0: float = lerpf(from, to, float(column) / columns)
		var x1: float = lerpf(from, to, float(column + 1) / columns)
		for row: int in rows:
			var y1: float = lerpf(top, floor_y, float(row) / rows)
			var y0: float = lerpf(top, floor_y, float(row + 1) / rows)
			var singe: Vector4 = Vector4(
				_soot(work, x0, y1), _soot(work, x1, y1), _soot(work, x1, y0), _soot(work, x0, y0)
			)
			by.quad(
				Vector3(x0, y1, half), Vector3(x1, y1, half), Vector3(x1, y0, half),
				Vector3(x0, y0, half), uv + Vector2(x0 - from, top - y1), singe
			)
			by.quad(
				Vector3(x1, y1, -half), Vector3(x0, y1, -half), Vector3(x0, y0, -half),
				Vector3(x1, y0, -half), uv + Vector2(1.7 + to - x1, 0.9 + top - y1),
				Vector4(singe.y, singe.x, singe.w, singe.z)
			)
	by.burn = work.soot(0.6)
	if beside.x < top:
		var low: float = maxf(beside.x, floor_y)
		by.quad(
			Vector3(from, top, -half), Vector3(from, top, half), Vector3(from, low, half),
			Vector3(from, low, -half), uv + Vector2(0.4, 0.2)
		)
	if beside.y < top:
		var low: float = maxf(beside.y, floor_y)
		by.quad(
			Vector3(to, top, half), Vector3(to, top, -half), Vector3(to, low, -half),
			Vector3(to, low, half), uv + Vector2(1.2, 0.6)
		)
	by.ash = work.ash
	by.quad(
		Vector3(from, top, -half), Vector3(to, top, -half), Vector3(to, top, half),
		Vector3(from, top, half), uv
	)
	if work.is_raised:
		by.ash = 0.0
		by.burn = work.soot(1.3)
		by.quad(
			Vector3(from, floor_y, half), Vector3(to, floor_y, half), Vector3(to, floor_y, -half),
			Vector3(from, floor_y, -half), uv
		)


## Soot rises: hardly any at the foot, most under the top, in broad patches.
static func _soot(work: KitWork, x: float, y: float) -> float:
	var patch: float = sin(x * 1.31 + work.shape * 2.1) * 0.5 + sin(
		x * 0.47 - y * 0.9 + work.shape
	) * 0.5
	return maxf(work.soot(clampf(y / 3.4, 0.0, 1.0)) * (1.0 + patch * 0.6), 0.0)


## The stones along the top.
static func _head(work: KitWork, from: float, to: float, top: float, head: Head) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	var thick: float = work.size.z
	var x: float = from
	while x < to - 0.02:
		var long: float = by.rng.randf_range(0.42, 0.8)
		if head == Head.COPED:
			long = by.rng.randf_range(0.7, 1.15)
		elif head == Head.BROKEN:
			long = by.rng.randf_range(0.26, 0.55)
		if to - x - long < 0.2:
			long = to - x
		var middle: float = x + long * 0.5
		x += long
		if head == Head.COPED:
			# Half-round slabs, some of them pushed about, a few gone.
			var over: float = by.rng.randf_range(0.02, 0.05)
			work.stone(
				Vector3(middle, top - COPING * 0.5 + 0.02, by.rng.randf_range(-0.02, 0.02)),
				Vector3(long * 0.985, COPING, thick + over * 2.0),
				Basis(Vector3.UP, by.rng.randf_range(-0.02, 0.02))
			)
			continue
		var rows: int = 2 if thick > 0.45 and (head == Head.BROKEN or by.rng.randf() < 0.35) else 1
		for row: int in rows:
			var tall: float = by.rng.randf_range(0.14, 0.24)
			var rise: float = by.rng.randf_range(-0.05, 0.035)
			if head == Head.BROKEN:
				rise = by.rng.randf_range(-0.09, 0.08)
			var deep: float = thick / rows + PROUD * 2.0
			var across: float = 0.0 if rows == 1 else (row - 0.5) * thick * 0.5
			work.stone(
				Vector3(middle, top + rise - tall * 0.5, across), Vector3(long * 0.97, tall, deep),
				Basis(Vector3.UP, by.rng.randf_range(-0.05, 0.05))
			)


## A torn end at `x`: every second course reaches out.
static func _teeth(work: KitWork, x: float, way: float, top: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	var y: float = 0.02
	while y < top - 0.12:
		var tall: float = by.rng.randf_range(0.18, 0.32)
		var out: float = by.rng.randf_range(-0.04, 0.05)
		var long: float = by.rng.randf_range(0.28, 0.5)
		work.stone(
			Vector3(x + way * (out - long * 0.5), y + tall * 0.5, 0.0),
			Vector3(long, tall * 0.97, work.size.z + PROUD * 2.0),
			Basis(Vector3.UP, by.rng.randf_range(-0.04, 0.04))
		)
		y += tall
