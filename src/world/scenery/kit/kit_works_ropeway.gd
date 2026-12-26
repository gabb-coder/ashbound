class_name KitWorksRopeway
extends RefCounted
## How stone left the works by the air: the timber towers of a ropeway, the
## cable between them and the trays on it, the house it ran out of.

const MODULES: Dictionary[StringName, Vector3] = {
	&"ropeway_tower": Vector3(4.6, 12.5, 4.6), &"ropeway_cable": Vector3(56.0, 5.0, 3.0),
	&"ropeway_cable_down": Vector3(16.0, 12.0, 3.0), &"ropeway_tray": Vector3(1.5, 2.6, 1.1),
	&"ropeway_house": Vector3(9.0, 9.5, 7.0),
}
const RAISED: Array[StringName] = [&"ropeway_cable", &"ropeway_cable_down", &"ropeway_tray"]
const CABLE: float = 0.045
## How far either cable is from the middle, m.
const APART: float = 1.45
## How thick a post of the house is, m, and one that is seen from far off: thinner
## ones would be left out there (FarLook.MOST), and the roof would float.
const POST: float = 0.24
const POST_AFAR: float = 0.32


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"ropeway_tower": _tower(work)
		&"ropeway_cable": _cable(work)
		&"ropeway_cable_down": _cable_down(work)
		&"ropeway_tray": _tray(work)
		&"ropeway_house": _house(work)


## Four legs that draw together, braced on every side; an arm across the head
## with a sheave at either end. The cable runs along x.
static func _tower(work: KitWork) -> void:
	var out: float = work.size.x * 0.5
	var high: float = work.size.y
	var turned: Array[Vector3] = [
		Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(-1, 0, -1), Vector3(1, 0, -1)
	]
	var legs: Array[Array] = []
	for corner: Vector3 in turned:
		var foot: Vector3 = corner * out + Vector3.DOWN * 1.2
		var head: Vector3 = corner * 0.55 + Vector3.UP * (high - 0.5)
		legs.append([foot, head])
		work.beam(foot, head, 0.26, 0.26, Vector3.RIGHT, Vector2(work.burn * 0.3, work.burn * 0.9))
	for side: int in 4:
		var a: Array = legs[side]
		var b: Array = legs[(side + 1) % 4]
		var shares: Array[float] = [0.12, 0.42, 0.68, 0.9]
		for level: int in shares.size():
			var from: Vector3 = (a[0] as Vector3).lerp(a[1], shares[level])
			work.beam(
				from, (b[0] as Vector3).lerp(b[1], shares[level]), 0.12, 0.16, Vector3.UP,
				Vector2(-1.0, -1.0), level > 0
			)
			if level == 3 or work.rng.randf() < 0.12:
				continue
			work.beam(
				from, (b[0] as Vector3).lerp(b[1], shares[level + 1]), 0.07, 0.14, Vector3.UP,
				Vector2(-1.0, -1.0), false
			)
	work.beam(
		Vector3(0.0, high - 0.35, -APART - 0.35), Vector3(0.0, high - 0.35, APART + 0.35), 0.3, 0.34
	)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(0.0, high - 1.6, side * 0.55), Vector3(0.0, high - 0.5, side * (APART + 0.1)),
			0.14, 0.14, Vector3.RIGHT, Vector2(-1.0, -1.0), false
		)
		_wheel(work, Vector3(0.0, high - 0.05, side * APART), 0.3, Vector3.BACK)


static func _wheel(work: KitWork, at: Vector3, out: float, axis: Vector3) -> void:
	work.pole(
		at - axis * 0.06, at + axis * 0.06, out, out, Vector2.ZERO, false, SceneryMaterials.IRON, 12
	)


## Both cables from one tower to the next, sagging to their middle: `size.x`
## is the span and `size.y` the sag. Its own foot is where they are lowest.
static func _cable(work: KitWork) -> void:
	for side: float in [-1.0, 1.0]:
		var points: PackedVector3Array = PackedVector3Array()
		for step: int in 13:
			var share: float = step / 6.0 - 1.0
			points.append(Vector3(
				share * work.size.x * 0.5, share * share * work.size.y, side * APART
			))
		_rope(work, points)


## Where it was torn off: down from a head at -x, `size.y` high, to the
## ground, and along that.
static func _cable_down(work: KitWork) -> void:
	for side: float in [-1.0, 1.0]:
		var points: PackedVector3Array = PackedVector3Array()
		var far: float = 1.0 if side < 0.0 else 0.72
		for step: int in 13:
			var share: float = step / 12.0
			points.append(Vector3(
				(share * far - 0.5) * work.size.x,
				work.size.y * pow(maxf(1.0 - share * 1.5, 0.0), 1.7) + 0.05,
				side * APART + sin(share * 5.0) * share * 0.9 * side
			))
		_rope(work, points)


static func _rope(work: KitWork, points: PackedVector3Array) -> void:
	for index: int in points.size():
		work.reach(points[index], Vector3.ONE * CABLE * 2.4)
	if not work.is_drawn:
		return
	var radii: PackedFloat32Array = PackedFloat32Array()
	radii.resize(points.size())
	radii.fill(CABLE)
	var by: KitMesh = work.mesh(SceneryMaterials.IRON)
	by.tint = Color.WHITE * 0.35
	by.tube(points, radii, 4)


## A hanging tray with a block still on it; `size.y` from its floor up to the
## cable it hangs on.
static func _tray(work: KitWork) -> void:
	var size: Vector3 = work.size
	var half: Vector3 = size * 0.5
	work.beam(
		Vector3(0.0, 0.05, -half.z), Vector3(0.0, 0.05, half.z), size.x, 0.1, Vector3.RIGHT,
		Vector2.ZERO
	)
	if work.shape % 3 != 0:
		work.dressed(Vector3(0.05, 0.37, 0.0), Vector3(size.x * 0.7, 0.54, size.z * 0.72))
	for x: float in [-1.0, 1.0]:
		work.iron(
			Vector3(x * (half.x - 0.05), 0.05, 0.0), Vector3(x * 0.1, size.y - 0.35, 0.0), 0.07, 0.05,
			Vector3.BACK
		)
	work.iron(
		Vector3(0.0, size.y - 0.45, 0.0), Vector3(0.0, size.y - 0.05, 0.0), 0.14, 0.09, Vector3.BACK
	)
	_wheel(work, Vector3(-0.14, size.y + 0.06, 0.0), 0.12, Vector3.BACK)
	_wheel(work, Vector3(0.14, size.y + 0.06, 0.0), 0.12, Vector3.BACK)


## Where the trays came in, round the great wheel and out again at +x: a
## stone ground floor open at both ends, a timber loft on it under half a
## roof.
static func _house(work: KitWork) -> void:
	var size: Vector3 = work.size
	var half: Vector3 = size * 0.5
	var floor_up: float = 3.4
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = Vector3(0.0, floor_up * 0.5 - 0.7, side * (half.z - 0.35))
		var wall: Vector3 = Vector3(size.x, floor_up + 1.4, 0.7)
		work.solid(at, wall, KitWork.STONE)
		if work.is_drawn:
			var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
			by.tint = work.stone_tint
			by.burn = work.burn * 0.3
			by.box(at, wall, Basis.IDENTITY, KitMesh.Cut.SHARP, true)
	# From far off: the walls and the loft's floor as one block, the roof, and
	# the posts, those under its whole side first.
	var top: float = floor_up + 0.43
	work.plains.append(ScenerySolid.make(
		Transform3D(Basis.IDENTITY, Vector3.UP * (top - 1.4) * 0.5),
		Vector3(half.x, (top + 1.4) * 0.5, half.z), KitWork.STONE
	))
	for index: int in 4:
		var x: float = (index / 3.0 - 0.5) * (size.x - 0.4)
		work.beam(
			Vector3(x, floor_up + 0.16, -half.z), Vector3(x, floor_up + 0.16, half.z), 0.26, 0.32
		)
		var burnt: float = work.burn * (1.3 if index == 0 else 0.4)
		for side: float in [-1.0, 1.0]:
			var foot: Vector3 = Vector3(x, floor_up + 0.3, side * (half.z - 0.2))
			var head: Vector3 = Vector3(foot.x, size.y - (2.6 if index > 0 else 4.0), foot.z)
			work.beam(foot, head, POST, POST, Vector3.RIGHT, Vector2(work.burn * 0.2, burnt))
			work.plain(foot, head, POST_AFAR if index > 0 and side > 0.0 else POST, KitWork.WOOD)
			if index > 0:
				work.beam(
					Vector3(x, size.y - 2.7, side * half.z), Vector3(x, size.y - 0.1, 0.0), 0.16, 0.22,
					Vector3.RIGHT, Vector2(work.burn * 0.2, burnt)
				)
	work.solid(
		Vector3(0.0, floor_up + 0.38, 0.0), Vector3(size.x, 0.1, size.z - 0.4), KitWork.WOOD
	)
	for board: int in 14:
		var x: float = ((board + 0.5) / 14.0 - 0.5) * size.x
		work.beam(
			Vector3(x, floor_up + 0.38, -half.z + 0.2), Vector3(x, floor_up + 0.38, half.z - 0.2),
			size.x / 14.0 - 0.02, 0.06, Vector3.RIGHT, Vector2(-1.0, -1.0), false
		)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(-half.x * 0.3, size.y - 2.6, side * (half.z - 0.2)),
			Vector3(half.x + 1.2, size.y - 2.6, side * (half.z - 0.2)), 0.22, 0.24, Vector3.UP
		)
		# Half a roof: tarred boards on the side away from the fire.
		var foot: Vector3 = Vector3(half.x * 0.36, size.y - 2.6, side * (half.z + 0.2))
		var head: Vector3 = Vector3(half.x * 0.36, size.y + 0.05, side * 0.05)
		if side > 0.0:
			_leaf(work, foot, head, size.x * 0.62)
		else:
			_leaf(work, foot.lerp(head, 0.35), head, size.x * 0.36)
	_wheel(work, Vector3(0.6, floor_up + 2.1, 0.0), APART, Vector3.UP)
	work.pole(
		Vector3(0.6, floor_up + 0.4, 0.0), Vector3(0.6, floor_up + 2.6, 0.0), 0.16, 0.14, Vector2.ZERO,
		true, SceneryMaterials.TIMBER, 8
	)


## A leaf of a roof, `wide` m along x.
static func _leaf(work: KitWork, foot: Vector3, head: Vector3, wide: float) -> void:
	var up: Vector3 = (head - foot).normalized()
	var turn: Basis = Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up))
	work.solid((foot + head) * 0.5, Vector3(wide, foot.distance_to(head), 0.09), KitWork.WOOD, turn)
	work.plains.append(work.solids[-1])
	var count: int = roundi(wide / 0.3)
	for index: int in count:
		var x: Vector3 = Vector3.RIGHT * ((index + 0.5) / count - 0.5) * wide
		work.beam(
			foot + x, head + x, wide / count - 0.012, 0.06, Vector3.RIGHT,
			Vector2(work.burn * 0.5, work.burn * work.rng.randf_range(0.6, 1.2)), false
		)
