class_name KitTimber
extends RefCounted
## Timber that carries or carried something: posts, beams, trusses, rafters,
## stacks of baulks. Burnt from the end that stood nearest the fire.

const MODULES: Dictionary[StringName, Vector3] = {
	&"beam": Vector3(4.0, 0.24, 0.24), &"beam_up": Vector3(4.0, 0.24, 0.24),
	&"post": Vector3(0.28, 3.4, 0.28), &"truss": Vector3(6.0, 3.4, 0.24),
	&"truss_broken": Vector3(6.0, 3.4, 0.24), &"rafters": Vector3(4.2, 2.4, 2.8),
	&"baulk_stack": Vector3(4.0, 0.75, 1.6), &"poles_down": Vector3(3.0, 0.28, 1.4),
}
const RAISED: Array[StringName] = [&"beam_up", &"truss", &"truss_broken", &"rafters"]


static func build(work: KitWork, module: StringName) -> void:
	work.fittings = SceneryMaterials.TIMBER
	var half: Vector3 = work.size * 0.5
	match module:
		&"beam", &"beam_up":
			var burnt: float = work.burn
			var ends: Vector2 = Vector2(burnt * 0.5, minf(burnt * 1.7, 1.0))
			work.beam(
				Vector3(-half.x, half.y, 0.0), Vector3(half.x, half.y, 0.0), work.size.z,
				work.size.y, Vector3.BACK, ends
			)
		&"post": _post(work)
		&"truss", &"truss_broken": _truss(work, module == &"truss_broken")
		&"rafters": _rafters(work)
		&"baulk_stack": _baulks(work)
		&"poles_down": _poles_down(work)


## Stands on a pad stone; its head is notched where a beam lay in it.
static func _post(work: KitWork) -> void:
	var lean: Vector3 = Vector3(
		work.rng.randf_range(-0.02, 0.02), 1.0, work.rng.randf_range(-0.02, 0.02)
	).normalized()
	var singe: Vector2 = Vector2(work.burn * 0.35, minf(work.burn * 1.6, 1.0))
	work.dressed(
		Vector3(0.0, 0.02, 0.0), Vector3(work.size.x + 0.22, 0.36, work.size.z + 0.22),
		Basis(Vector3.UP, 0.08), false
	)
	var side: Vector3 = lean.cross(Vector3.BACK).normalized()
	work.solid(
		lean * (work.size.y * 0.5 - 0.15), Vector3(work.size.x, work.size.y + 0.3, work.size.z),
		KitWork.WOOD, Basis(side, lean, side.cross(lean))
	)
	work.beam(
		Vector3.DOWN * 0.3, lean * (work.size.y - 0.22), work.size.x, work.size.z, Vector3.RIGHT,
		singe, false
	)
	work.beam(
		lean * (work.size.y - 0.26) + Vector3(0.0, 0.0, work.size.z * 0.26),
		lean * work.size.y + Vector3(0.0, 0.0, work.size.z * 0.26), work.size.x * 0.96,
		work.size.z * 0.42, Vector3.RIGHT, Vector2(singe.y, singe.y) * 0.9, false
	)


## Two principals, a tie, a post between and two struts; its foot is the top
## of the wall. A broken one has lost most of one side.
static func _truss(work: KitWork, is_broken: bool) -> void:
	var half: float = work.size.x * 0.5
	var high: float = work.size.y
	var deep: float = work.size.z
	var burnt: float = work.burn
	var some: Vector2 = Vector2(burnt * 0.5, burnt * 0.9)
	work.beam(
		Vector3(-half, 0.14, 0.0), Vector3(half, 0.14, 0.0), deep * 0.95, 0.28, Vector3.BACK,
		Vector2(burnt * 0.5, burnt * 0.5)
	)
	var left: float = 0.42 if is_broken else 1.0
	work.beam(
		Vector3(-half + 0.1, 0.24, 0.0), Vector3(0.05, high - 0.1, 0.0), deep * 0.9, 0.24,
		Vector3.BACK, some
	)
	var foot: Vector3 = Vector3(half - 0.1, 0.24, 0.0)
	work.beam(
		foot, foot.lerp(Vector3(-0.05, high - 0.1, 0.0), left), deep * 0.9, 0.24, Vector3.BACK,
		Vector2(burnt * 0.5, 1.0 if is_broken else burnt * 0.9)
	)
	work.beam(
		Vector3(0.0, 0.2, 0.0), Vector3(0.0, high, 0.0), 0.2, deep * 0.85, Vector3.RIGHT, some
	)
	for side: float in [-1.0, 1.0]:
		if is_broken and side > 0.0:
			continue
		work.beam(
			Vector3(side * 0.1, 0.5, 0.0), Vector3(side * half * 0.5, high * 0.52, 0.0), 0.14, 0.14,
			Vector3.BACK, some
		)
	# The iron strap that holds tie and post together.
	work.iron(
		Vector3(-0.14, 0.02, 0.0), Vector3(-0.14, 0.62, 0.0), 0.06, deep + 0.03, Vector3.RIGHT,
		false
	)
	work.iron(
		Vector3(0.14, 0.02, 0.0), Vector3(0.14, 0.62, 0.0), 0.06, deep + 0.03, Vector3.RIGHT, false
	)


## Rafters up one slope and the battens that are left on them. `size`: along
## the ridge, how high it climbs, how far across. They climb toward -z.
static func _rafters(work: KitWork) -> void:
	var foot: float = work.size.z * 0.5
	var count: int = maxi(roundi(work.size.x / 0.9) + 1, 2)
	var way: Vector3 = Vector3(0.0, work.size.y, -work.size.z)
	for index: int in count:
		var x: float = (float(index) / (count - 1) - 0.5) * (work.size.x - 0.12)
		var left: float = 1.0
		if work.burn > 0.3 and work.rng.randf() < 0.3:
			left = work.rng.randf_range(0.35, 0.8)
		work.beam(
			Vector3(x, 0.0, foot), Vector3(x, 0.0, foot) + way * left, 0.1, 0.15, Vector3.RIGHT,
			Vector2(work.burn * 0.6, 1.0 if left < 1.0 else work.burn)
		)
	var out: Vector3 = Vector3(0.0, work.size.z, work.size.y).normalized() * 0.09
	for batten: int in 3:
		var from: float = work.rng.randf_range(-0.5, -0.1)
		var to: float = work.rng.randf_range(0.0, 0.5)
		var at: Vector3 = Vector3(0.0, 0.0, foot) + way * (0.12 + batten * 0.17) + out
		work.beam(
			at + Vector3(from * work.size.x, 0.0, 0.0), at + Vector3(to * work.size.x, 0.0, 0.0),
			0.06, 0.04, way, Vector2(work.burn, 0.95), false
		)


## Squared baulks laid crosswise to season, and charred where they lay.
static func _baulks(work: KitWork) -> void:
	work.solid(
		Vector3(0.0, (work.size.y - 0.1) * 0.5, 0.0),
		Vector3(work.size.x * 0.97, work.size.y + 0.1, work.size.z), KitWork.WOOD
	)
	var layers: int = maxi(roundi(work.size.y / 0.3), 1)
	var tall: float = work.size.y / layers
	for layer: int in layers:
		for side: float in [-0.36, 0.0, 0.36]:
			work.beam(
				Vector3(side * work.size.x, (layer + 0.12) * tall, -work.size.z * 0.5),
				Vector3(side * work.size.x, (layer + 0.12) * tall, work.size.z * 0.5), 0.08,
				tall * 0.24, Vector3.RIGHT, Vector2(-1.0, -1.0), false
			)
		var count: int = maxi(roundi(work.size.z / 0.3), 2)
		for index: int in count:
			if layer == layers - 1 and work.rng.randf() < 0.2:
				continue
			var z: float = ((index + 0.5) / count - 0.5) * work.size.z
			var out: float = work.rng.randf_range(-0.1, 0.1)
			work.beam(
				Vector3(-work.size.x * 0.47 + out, (layer + 0.62) * tall, z),
				Vector3(work.size.x * 0.47 + out, (layer + 0.62) * tall, z),
				work.size.z / count * 0.88, tall * 0.74, Vector3.BACK,
				Vector2(
					work.burn * work.rng.randf_range(0.2, 0.9),
					work.burn * work.rng.randf_range(0.6, 1.4)
				),
				false
			)


## A load of fence posts, slid off and left where they rolled.
static func _poles_down(work: KitWork) -> void:
	for index: int in 9:
		var is_upper: bool = index >= 6
		var z: float = (index - 2.5) * 0.17 if not is_upper else (index - 7.2) * 0.22
		var turn: float = work.rng.randf_range(-0.12, 0.12) + (0.35 if index == 5 else 0.0)
		var way: Vector3 = Vector3(
			cos(turn), 0.0, sin(turn)
		) * work.size.x * work.rng.randf_range(0.4, 0.48)
		var middle: Vector3 = Vector3(
			work.rng.randf_range(-0.15, 0.15), 0.19 if is_upper else 0.06, z
		)
		work.pole(
			middle - way, middle + way, 0.07, 0.055,
			Vector2(work.burn * 0.3, minf(work.burn * 1.6, 1.0)), false, SceneryMaterials.TIMBER, 5
		)
