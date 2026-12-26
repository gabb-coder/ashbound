class_name KitHamletInside
extends RefCounted
## What is left in a house: the hearth, the stair that goes nowhere now, the
## joists of a floor most of whose boards have gone, and what was too heavy to
## take away.

const MODULES: Dictionary[StringName, Vector3] = {
	&"hearth": Vector3(2.1, 2.5, 0.7), &"stair_stub": Vector3(1.2, 1.0, 1.0),
	&"dresser": Vector3(1.5, 2.42, 0.45), &"old_table": Vector3(1.7, 0.76, 0.85),
	&"bed_frame": Vector3(2.0, 1.05, 1.05), &"joists": Vector3(4.5, 0.2, 5.1),
	&"floor_left": Vector3(4.5, 0.26, 5.1),
}
const RAISED: Array[StringName] = [&"joists", &"floor_left"]
## Wood that was scrubbed, and iron gone brown.
const SCRUBBED: Color = Color(1.0, 0.96, 0.9)


static func build(work: KitWork, module: StringName) -> void:
	work.fittings = SceneryMaterials.TIMBER
	match module:
		&"hearth": _hearth(work)
		&"stair_stub": _stair(work)
		&"dresser": _dresser(work)
		&"old_table": _table(work)
		&"bed_frame": _bed(work)
		&"joists": _joists(work, 0.0)
		&"floor_left": _joists(work, 0.55)


## The breast of a chimney with its fireplace, black at the back. Its back is
## at -z, against a gable.
static func _hearth(work: KitWork) -> void:
	var size: Vector3 = work.size
	var half: Vector3 = size * 0.5
	var mouth: Vector2 = Vector2(1.05, 1.1)
	var deep: float = size.z - 0.16
	for side: float in [-1.0, 1.0]:
		work.solid(
			Vector3(side * (half.x + mouth.x * 0.5) * 0.5, (size.y - 0.4) * 0.5, 0.0),
			Vector3(half.x - mouth.x * 0.5, size.y + 0.4, size.z), KitWork.STONE
		)
	work.solid(
		Vector3(0.0, (size.y + mouth.y) * 0.5, 0.0), Vector3(mouth.x, size.y - mouth.y, size.z),
		KitWork.STONE
	)
	work.solid(
		Vector3(0.0, mouth.y * 0.5, -half.z + 0.08), Vector3(mouth.x, mouth.y, 0.16), KitWork.STONE
	)
	if not work.is_drawn:
		return
	KitHamletBay.faces(
		work, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, half.z)), size.x, -0.4, size.y,
		Rect2(-mouth.x * 0.5, -0.4, mouth.x, mouth.y + 0.4), 0.6, deep, true
	)
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	by.tint = work.stone_tint * 0.35
	by.burn = 0.9
	by.quad(
		Vector3(-mouth.x * 0.5, mouth.y, half.z - deep), Vector3(mouth.x * 0.5, mouth.y, half.z - deep),
		Vector3(mouth.x * 0.5, -0.4, half.z - deep), Vector3(-mouth.x * 0.5, -0.4, half.z - deep)
	)
	by.tint = work.stone_tint * 0.85
	by.burn = work.burn * 0.3
	for side: float in [-1.0, 1.0]:
		var near: float = half.z * side
		by.quad(
			Vector3(side * half.x, size.y, near), Vector3(side * half.x, size.y, -near),
			Vector3(side * half.x, -0.4, -near), Vector3(side * half.x, -0.4, near)
		)
	by.ash = work.ash
	by.quad(
		Vector3(-half.x, size.y, -half.z), Vector3(half.x, size.y, -half.z),
		Vector3(half.x, size.y, half.z), Vector3(-half.x, size.y, half.z)
	)
	# The mantel is one baulk, and a slab lies before the fire.
	work.beam(
		Vector3(-half.x - 0.04, mouth.y + 0.16, half.z - 0.02),
		Vector3(half.x + 0.04, mouth.y + 0.16, half.z - 0.02), 0.2, 0.26, Vector3.BACK,
		Vector2(0.3, 0.3), false
	)
	work.dressed(
		Vector3(0.0, 0.02, half.z + 0.24), Vector3(1.3, 0.16, 0.52), Basis.IDENTITY, false
	)


## The three stone steps a wooden stair stood on.
static func _stair(work: KitWork) -> void:
	var tall: float = work.size.y / 4.0
	var each: float = work.size.x / 4.0
	for step: int in 4:
		var from: float = -work.size.x * 0.5 + step * each
		var sunk: float = 0.4 if step == 0 else 0.0
		work.dressed(
			Vector3((from + work.size.x * 0.5) * 0.5, (step + 0.5) * tall - sunk * 0.5, 0.0),
			Vector3(work.size.x * 0.5 - from, tall + sunk, work.size.z)
		)


## Shelves over a cupboard, one door of it hanging. Its back is at -z.
static func _dresser(work: KitWork) -> void:
	var size: Vector3 = work.size
	var half: Vector3 = size * 0.5
	work.solid(Vector3(0.0, 0.45, 0.0), Vector3(size.x, 0.9, size.z), KitWork.WOOD)
	work.solid(
		Vector3(0.0, (0.9 + size.y) * 0.5, -half.z + 0.13), Vector3(size.x, size.y - 0.9, 0.26),
		KitWork.WOOD
	)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.tint = Color(0.62, 0.56, 0.5)
	by.box(Vector3(0.0, 0.44, 0.0), Vector3(size.x - 0.04, 0.88, size.z - 0.04))
	by.box(Vector3(0.0, (0.9 + size.y) * 0.5, -half.z + 0.02), Vector3(size.x, size.y - 0.9, 0.03))
	for side: float in [-1.0, 1.0]:
		by.box(
			Vector3(side * (half.x - 0.02), (0.9 + size.y) * 0.5, -half.z + 0.13),
			Vector3(0.05, size.y - 0.9, 0.26)
		)
	for shelf: float in [0.9, 1.4, 1.9, size.y - 0.03]:
		var is_low: bool = shelf < 1.0
		by.box(
			Vector3(0.0, shelf - 0.02, 0.0 if is_low else -half.z + 0.13),
			Vector3(size.x, 0.05, size.z if is_low else 0.26), Basis.IDENTITY, KitMesh.Cut.WORN, true
		)
	by.tint = Color(0.8, 0.74, 0.66)
	for door: int in 2:
		by.box(
			Vector3((door - 0.5) * size.x * 0.48, 0.42 - door * 0.03, half.z - 0.01),
			Vector3(size.x * 0.42, 0.66, 0.03), Basis(Vector3.BACK, door * -0.05)
		)


static func _table(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	work.solid(
		Vector3(0.0, work.size.y - 0.04, 0.0), Vector3(work.size.x, 0.08, work.size.z), KitWork.WOOD
	)
	if work.is_drawn:
		for board: int in 4:
			var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
			by.tint = SCRUBBED * by.rng.randf_range(0.8, 1.0)
			by.box(
				Vector3(0.0, work.size.y - 0.04, (board - 1.5) * work.size.z / 4.0),
				Vector3(work.size.x, 0.06, work.size.z / 4.0 - 0.015), Basis.IDENTITY,
				KitMesh.Cut.WORN, true, KitPhoto.board(by.rng, 0.2, work.size.x)
			)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var at: Vector3 = Vector3(x * (half.x - 0.12), 0.0, z * (half.z - 0.1))
			work.beam(at + Vector3.DOWN * 0.1, at + Vector3.UP * (work.size.y - 0.08), 0.09, 0.09)


## An iron bedstead without its mattress, the head of it toward -x.
static func _bed(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	for side: float in [-1.0, 1.0]:
		work.iron(
			Vector3(-half.x, 0.46, side * (half.z - 0.03)),
			Vector3(half.x, 0.46, side * (half.z - 0.03)), 0.05, 0.07, Vector3.BACK
		)
	for slat: int in 5:
		var x: float = lerpf(-half.x + 0.2, half.x - 0.2, slat / 4.0)
		work.iron(
			Vector3(x, 0.45, -half.z), Vector3(x, 0.45, half.z), 0.05, 0.02, Vector3.RIGHT, false
		)
	for end: float in [-1.0, 1.0]:
		var high: float = work.size.y if end < 0.0 else 0.72
		for side: float in [-1.0, 1.0]:
			work.iron(
				Vector3(end * half.x, -0.1, side * (half.z - 0.03)),
				Vector3(end * half.x, high, side * (half.z - 0.03)), 0.05, 0.05
			)
		work.iron(
			Vector3(end * half.x, high - 0.03, -half.z), Vector3(end * half.x, high - 0.03, half.z),
			0.05, 0.05
		)
		for bar: int in 3:
			work.iron(
				Vector3(end * half.x, 0.46, (bar - 1) * half.z * 0.45),
				Vector3(end * half.x, high - 0.05, (bar - 1) * half.z * 0.45), 0.03, 0.03,
				Vector3.RIGHT, false
			)


## The beams of an upper floor from wall to wall across the house (z), two or
## three of them broken; `boards`: the share that still has its boards, from
## -x on.
static func _joists(work: KitWork, boards: float) -> void:
	var half: Vector3 = work.size * 0.5
	var count: int = maxi(roundi(work.size.x / 0.75), 3)
	for index: int in count:
		var x: float = lerpf(-half.x + 0.1, half.x - 0.1, float(index) / (count - 1))
		var is_whole: bool = x < half.x * (boards * 2.0 - 1.0) + 0.4 or work.rng.randf() < 0.55
		var to: float = half.z if is_whole else lerpf(-half.z, half.z, work.rng.randf_range(0.2, 0.5))
		work.beam(
			Vector3(x, 0.09, -half.z), Vector3(x, 0.09, to), 0.12, 0.18, Vector3.RIGHT,
			Vector2(-1.0, -1.0 if is_whole else 1.0)
		)
	if boards <= 0.0:
		return
	var rows: int = 5
	for row: int in rows:
		var long: float = work.size.x * clampf(boards + work.rng.randf_range(-0.2, 0.15), 0.1, 1.0)
		var wide: float = work.size.z / rows
		var z: float = -half.z + (row + 0.5) * wide
		work.solid(
			Vector3(-half.x + long * 0.5, 0.205, z), Vector3(long, 0.05, wide), KitWork.WOOD
		)
		if not work.is_drawn:
			continue
		for board: int in 4:
			var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
			by.tint = Color(0.8, 0.76, 0.7) * by.rng.randf_range(0.75, 1.0)
			var out: float = long + by.rng.randf_range(-0.09, 0.09)
			by.box(
				Vector3(-half.x + out * 0.5, 0.205, z + (board - 1.5) * wide * 0.25),
				Vector3(out, 0.04, wide * 0.24), Basis.IDENTITY, KitMesh.Cut.SHARP, true,
				KitPhoto.board(by.rng, 0.2, out)
			)
