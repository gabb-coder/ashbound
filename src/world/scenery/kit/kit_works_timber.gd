class_name KitWorksTimber
extends RefCounted
## What the works yard's carpenters put up for themselves and the masons: open
## sheds, racks of drying plank, trestles for a slab.

const MODULES: Dictionary[StringName, Vector3] = {
	&"works_shed": Vector3(8.0, 3.9, 4.6), &"plank_rack": Vector3(3.8, 2.95, 0.6),
	&"trestle_slab": Vector3(3.2, 0.9, 1.4),
}
const SLATE: float = 0.3


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"works_shed": _shed(work)
		&"plank_rack": _planks(work)
		&"trestle_slab": _slab(work)


## Boarded on three sides and open to +z, under a roof of slate that falls to
## the back; what fire and wind left of it.
static func _shed(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	var back: float = work.size.y - 1.0
	var front: float = work.size.y - 0.24
	_boards(work, Vector3(-half.x, 0.0, -half.z), Vector3(half.x, 0.0, -half.z), back, back)
	_boards(work, Vector3(-half.x, 0.0, half.z - 0.3), Vector3(-half.x, 0.0, -half.z), front, back)
	_boards(work, Vector3(half.x, 0.0, -half.z), Vector3(half.x, 0.0, half.z - 0.3), back, front)
	# A post at either end stands against the wall that stops there, and braces
	# take the weight off the long plate between them.
	for side: float in [-1.0, 1.0]:
		var x: float = side * (half.x - 0.06)
		work.beam(
			Vector3(x, -0.3, half.z - 0.3), Vector3(x, front, half.z - 0.3), 0.2, 0.2, Vector3.RIGHT,
			Vector2(work.burn * 0.1, work.burn * 0.8), false
		)
		work.beam(
			Vector3(x, front - 1.3, half.z - 0.3), Vector3(x - side * 1.4, front, half.z - 0.3), 0.14,
			0.18, Vector3.BACK
		)
	work.beam(
		Vector3(-half.x - 0.1, front + 0.02, half.z - 0.3),
		Vector3(half.x + 0.1, front - 0.02, half.z - 0.3), 0.18, 0.24, Vector3.BACK
	)
	var foot: Vector3 = Vector3(0.0, back + 0.1, -half.z - 0.14)
	var head: Vector3 = Vector3(0.0, front + 0.28, half.z)
	var up: Vector3 = (head - foot).normalized()
	var turn: Basis = Basis(Vector3.RIGHT, up.cross(Vector3.RIGHT), up)
	var bays: int = maxi(roundi(work.size.x / 1.35), 2)
	var open: int = work.rng.randi_range(1, bays - 2)
	for bay: int in bays + 1:
		var x: Vector3 = Vector3.RIGHT * (float(bay) / bays - 0.5) * work.size.x
		work.beam(
			foot + x, head + x, 0.09, 0.15, Vector3.RIGHT,
			Vector2(work.burn * 0.4, work.burn), false
		)
	for bay: int in bays:
		if bay == open:
			continue
		var x: float = ((bay + 0.5) / bays - 0.5) * work.size.x
		var share: float = 1.0 if absi(bay - open) > 1 else work.rng.randf_range(0.45, 0.8)
		_slates(
			work, turn, foot + Vector3.RIGHT * x, up * foot.distance_to(head) * share,
			work.size.x / bays
		)


## An upright wall of boards from `from` to `to`, so high at either end; one
## or two of them are out.
static func _boards(
	work: KitWork, from: Vector3, to: Vector3, high_from: float, high_to: float
) -> void:
	var way: Vector3 = (to - from).normalized()
	var turn: Basis = Basis(way, Vector3.UP, way.cross(Vector3.UP))
	var long: float = from.distance_to(to)
	var high: float = minf(high_from, high_to)
	work.solid(
		(from + to) * 0.5 + Vector3.UP * high * 0.5, Vector3(long, high, 0.12), KitWork.WOOD, turn
	)
	var count: int = roundi(long / 0.23)
	for index: int in count:
		if work.rng.randf() < 0.05:
			continue
		var share: float = (index + 0.5) / count
		var at: Vector3 = from.lerp(to, share)
		var tall: float = lerpf(high_from, high_to, share) - work.rng.randf_range(0.0, 0.05)
		work.beam(
			at + Vector3.DOWN * 0.1, at + Vector3.UP * minf(tall, high + 0.08), long / count - 0.012,
			0.035, way, Vector2(work.burn * 0.3, work.burn * work.rng.randf_range(0.4, 1.3)), false
		)
	for y: float in [0.5, high - 0.4]:
		work.beam(
			from + Vector3.UP * y + turn.z * 0.05, to + Vector3.UP * y + turn.z * 0.05, 0.1, 0.05,
			Vector3.UP, Vector2(-1.0, -1.0), false
		)


## Slates up a slope from `foot`, `wide` m across, lapped, over boards.
static func _slates(work: KitWork, turn: Basis, foot: Vector3, slope: Vector3, wide: float) -> void:
	var long: float = slope.length()
	work.solid(foot + slope * 0.5 + turn.y * 0.1, Vector3(wide, 0.08, long), KitWork.STONE, turn)
	work.reach(foot + slope * 0.5 + turn.y * 0.1, Vector3(wide, 0.2, long), turn)
	if not work.is_drawn:
		return
	var under: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	under.tint = Color.WHITE * 0.6
	under.box(
		foot + slope * 0.5 + turn.y * 0.085, Vector3(wide, 0.02, long - 0.1), turn, KitMesh.Cut.SHARP,
		true
	)
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	var rows: int = roundi(long / SLATE)
	var across: int = maxi(roundi(wide / 0.45), 1)
	for row: int in rows:
		for index: int in across:
			if by.rng.randf() < 0.07:
				continue
			by.tint = KitPaving.SLATE * by.rng.randf_range(0.6, 1.1)
			by.burn = work.burn * by.rng.randf_range(0.0, 0.5)
			var at: Vector3 = foot + slope * ((row + 0.5) / rows) + turn * Vector3(
				((index + 0.5) / across - 0.5) * wide, 0.115 + 0.012 * (index % 2), 0.0
			)
			var right: Vector3 = turn.x * (wide / across * 0.5 - 0.006)
			var up: Vector3 = slope / rows * 0.62
			var lift: Vector3 = turn.y * 0.022
			by.quad(at + right + up, at - right + up, at - right - up + lift, at + right - up + lift)


## Planks stood on end to dry in two rows, back to back against a rail under
## one long cap.
static func _planks(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	work.solid(Vector3.UP * half.y, work.size, KitWork.WOOD)
	work.reach(Vector3.UP * half.y, work.size + Vector3.ONE * 0.12)
	var count: int = roundi(work.size.x / 0.27)
	for side: float in [-1.0, 1.0]:
		for index: int in count:
			if work.rng.randf() < 0.1:
				continue
			var x: float = ((index + 0.5) / count - 0.5) * (work.size.x - 0.1)
			var high: float = (work.size.y - 0.08) * work.rng.randf_range(0.9, 1.0)
			work.beam(
				Vector3(x, -0.05, side * (half.z - 0.03)),
				Vector3(x + work.rng.randf_range(-0.04, 0.04), high, side * half.z * 0.62), 0.24,
				0.045, Vector3.RIGHT,
				Vector2(work.burn * 0.2, work.burn * work.rng.randf_range(0.2, 1.2)), false
			)
	work.beam(
		Vector3(-half.x, work.size.y - 0.04, 0.0), Vector3(half.x, work.size.y - 0.04, 0.0),
		work.size.z, 0.07, Vector3.BACK, Vector2(-1.0, -1.0), false
	)
	for x: float in [-half.x + 0.1, half.x - 0.1]:
		work.beam(
			Vector3(x, 0.0, 0.0), Vector3(x, work.size.y - 0.08, 0.0), 0.16, 0.3, Vector3.RIGHT,
			Vector2(-1.0, -1.0), false
		)


## A slab on two trestles, sawn half way along: the saw is still in the cut.
static func _slab(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.solid(Vector3.UP * size.y * 0.5, size, KitWork.STONE)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.18)
	for x: float in [-size.x * 0.3, size.x * 0.3]:
		work.beam(
			Vector3(x, 0.52, -size.z * 0.5), Vector3(x, 0.52, size.z * 0.5), 0.16, 0.16,
			Vector3.RIGHT, Vector2.ZERO, false
		)
		for end: float in [-1.0, 1.0]:
			for way: float in [-1.0, 1.0]:
				work.beam(
					Vector3(x + way * 0.28, -0.05, end * size.z * 0.42),
					Vector3(x, 0.5, end * size.z * 0.36), 0.09, 0.09, Vector3.RIGHT, Vector2.ZERO,
					false
				)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWork.DRESSED)
	by.tint = KitWorksTram.FRESH * 0.92
	by.burn = 0.0
	var cut: float = size.x * by.rng.randf_range(-0.05, 0.2)
	KitWorksStone.block(by, Transform3D(
		Basis.IDENTITY, Vector3((cut - size.x * 0.5) * 0.5, size.y - 0.15, 0.0)
	), Vector3(size.x * 0.5 + cut, 0.3, size.z))
	for side: float in [-1.0, 1.0]:
		KitWorksStone.block(by, Transform3D(Basis.IDENTITY, Vector3(
			(cut + size.x * 0.5) * 0.5, size.y - 0.15, side * size.z * 0.253
		)), Vector3(size.x * 0.5 - cut, 0.3, size.z * 0.5 - 0.02))
	work.iron(
		Vector3(cut + 0.1, size.y - 0.04, 0.0), Vector3(size.x * 0.5, size.y - 0.02, 0.0), 0.12,
		0.012, Vector3.UP, false
	)
