class_name KitFieldsGrowth
extends RefCounted
## What was grown and tended round a farm: fruit trees and laid hedges.

const MODULES: Dictionary[StringName, Vector3] = {
	&"fruit_tree": Vector3(0.36, 3.8, 0.36), &"hedge_laid": Vector3(4.0, 1.0, 0.5),
	&"hedge_burnt": Vector3(4.0, 0.28, 0.7),
}
const RAISED: Array[StringName] = []
## Only the trunk of it is solid, as of every tree.
const BRANCHED: Array[StringName] = [&"fruit_tree"]
## How much of a fruit tree is trunk, and how many limbs it was pruned to.
const FORK: float = 0.32
const LIMBS: int = 5
## Each limb bends so often, has so many smaller ones, and, on a tree nobody
## prunes any more, so many upright shoots.
const BENDS: int = 3
const TWIGS: int = 4
const SHOOTS: int = 3


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"fruit_tree": _fruit_tree(work)
		&"hedge_laid": _hedge_laid(work)
		&"hedge_burnt": _hedge_burnt(work)


## Low and wide, as it was pruned: a short leaning trunk that parts into a
## few crooked limbs, all scorched, none burnt through.
static func _fruit_tree(work: KitWork) -> void:
	var thick: float = work.size.x * 0.5
	var high: float = work.size.y * FORK
	var lean: Vector3 = Vector3(
		work.rng.randf_range(-0.22, 0.22), 1.0, work.rng.randf_range(-0.22, 0.22)
	)
	var fork: Vector3 = lean * high
	work.solid(
		fork * 0.5, Vector3(thick * 1.8, fork.length(), thick * 1.8), KitWork.WOOD,
		Basis(Quaternion(Vector3.UP, fork.normalized()))
	)
	work.plains.append_array(work.solids)
	var ways: PackedVector3Array = PackedVector3Array()
	var longs: PackedFloat32Array = PackedFloat32Array()
	var first: float = work.rng.randf() * TAU
	for index: int in LIMBS:
		var angle: float = first + index * TAU / LIMBS + work.rng.randf_range(-0.3, 0.3)
		var up: float = work.rng.randf_range(0.55, 1.15)
		ways.append(Vector3(cos(angle), up, sin(angle)).normalized())
		longs.append((work.size.y - high) * work.rng.randf_range(0.66, 0.95))
		var tip: Vector3 = fork + ways[index] * longs[index]
		work.reach((fork + tip) * 0.5, Vector3.ONE * longs[index] * KitSnags.LIMB_REACH)
		# With its twigs it goes on upward.
		work.plain(
			fork, tip + Vector3.UP * longs[index] * KitSnags.BENT_UP, thick * 0.75, KitWork.WOOD
		)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.BARK)
	by.tint = Color.WHITE * by.rng.randf_range(0.8, 1.0)
	by.tube(
		[Vector3.DOWN * 0.3, fork * 0.3, fork * 0.75, fork + lean * 0.12],
		[thick * 1.2, thick, thick * 0.98, thick * 0.5], 8, [0.9, 0.75, 0.6, 0.6]
	)
	KitSnags.roots(by, thick * 0.75)
	for index: int in LIMBS:
		_limb(by, fork - ways[index] * thick * 0.3, ways[index], longs[index], thick * 0.62)


## Crooked, with shorter ones off it, and upright shoots along its back.
static func _limb(by: KitMesh, root: Vector3, way: Vector3, long: float, thick: float) -> void:
	var path: PackedVector3Array = [root]
	var heading: Vector3 = way
	for step: int in BENDS:
		heading = (heading + _astray(by, 0.32) + Vector3.UP * 0.1).normalized()
		path.append(path[step] + heading * long / BENDS)
	by.tube(path, [thick, thick * 0.74, thick * 0.5, thick * 0.12], 5, [0.8, 0.85, 0.9, 1.0])
	for twig: int in TWIGS:
		var from: Vector3 = path[1 + twig % 2]
		var out: Vector3 = (heading + _astray(by, 0.9) + Vector3.UP * 0.25).normalized()
		var reach: float = long * by.rng.randf_range(0.25, 0.5)
		by.tube(
			[from, from + out * reach * 0.5 + Vector3.UP * reach * 0.06, from + out * reach],
			[thick * 0.42, thick * 0.28, thick * 0.05], 3, [0.9, 0.95, 1.0]
		)
	for shoot: int in SHOOTS:
		var at: float = by.rng.randf_range(0.25, 0.9) * BENDS
		var bend: int = mini(int(at), BENDS - 1)
		var foot: Vector3 = path[bend].lerp(path[bend + 1], at - bend)
		var up: Vector3 = (Vector3.UP + _astray(by, 0.28)) * by.rng.randf_range(0.3, 0.75)
		by.tube([foot, foot + up * 0.5, foot + up], [0.016, 0.011, 0.003], 3, [0.9, 0.9, 1.0])


static func _astray(by: KitMesh, most: float) -> Vector3:
	return Vector3(
		by.rng.randf_range(-most, most), by.rng.randf_range(-most, most) * 0.5,
		by.rng.randf_range(-most, most)
	)


## Stems half cut through and laid over along the row, woven between stakes,
## a binding along the top. The fire took the leaves and left the work.
static func _hedge_laid(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	work.solid(
		Vector3(0.0, half.y - 0.05, 0.0), Vector3(work.size.x, work.size.y + 0.1, work.size.z * 0.8),
		KitWork.WOOD
	)
	work.reach(Vector3(0.0, half.y, 0.0), work.size + Vector3(0.2, 0.2, 0.3))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.BARK)
	by.tint = Color.WHITE * 0.9
	for stake: int in 6:
		var x: float = lerpf(-half.x + 0.1, half.x - 0.1, stake / 5.0)
		var side: float = by.rng.randf_range(-0.04, 0.04)
		by.tube(
			[Vector3(x, -0.3, side), Vector3(x, work.size.y * by.rng.randf_range(0.9, 0.98), side)],
			[0.04, 0.03], 5, [0.7, 0.95]
		)
	for stem: int in 58:
		var root: float = lerpf(-half.x, half.x - 0.5, stem / 57.0)
		var long: float = minf(by.rng.randf_range(1.0, 1.9), half.x - root)
		var low: float = by.rng.randf_range(-0.05, 0.72) * work.size.y
		var z: float = by.rng.randf_range(-0.6, 0.6) * half.z
		var from: Vector3 = Vector3(root, low, z)
		var rise: float = by.rng.randf_range(0.1, 0.34) * work.size.y
		var middle: Vector3 = from + Vector3(long * 0.5, rise * 0.7, by.rng.randf_range(-0.05, 0.05))
		var thick: float = by.rng.randf_range(0.012, 0.034)
		var to: Vector3 = from + Vector3(long, minf(rise, work.size.y * 0.98 - low), -z * 0.4)
		by.tube([from, middle, to], [thick, thick * 0.8, thick * 0.3], 3, [0.8, 0.85, 1.0])
		if stem % 2 == 0:
			continue
		by.tube(
			[middle, middle + Vector3(0.12, 0.13, signf(z + 0.01) * by.rng.randf_range(0.02, 0.05))],
			[thick * 0.5, 0.003], 3, [0.9, 1.0]
		)
	for bind: int in 2:
		var path: PackedVector3Array = PackedVector3Array()
		var radii: PackedFloat32Array = PackedFloat32Array()
		for step: int in 9:
			var weave: float = (1.0 if (step + bind) % 2 == 0 else -1.0) * 0.07
			path.append(
				Vector3(lerpf(-half.x, half.x, step / 8.0), work.size.y * 0.93 + weave * 0.3, weave)
			)
			radii.append(0.013)
		by.tube(path, radii, 4)


## Where the hedge burnt to the ground: the stools of it, in their row.
static func _hedge_burnt(work: KitWork) -> void:
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), work.size + Vector3(0.2, 0.0, 0.5))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.BARK)
	for stool: int in 9:
		var at: Vector3 = Vector3(
			((stool + by.rng.randf_range(0.1, 0.9)) / 9.0 - 0.5) * work.size.x * 0.94, 0.0,
			by.rng.randf_range(-0.12, 0.12)
		)
		for stem: int in by.rng.randi_range(3, 6):
			var way: Vector3 = Vector3(
				by.rng.randf_range(-0.7, 0.7), 1.0, by.rng.randf_range(-0.6, 0.6)
			)
			var high: float = by.rng.randf_range(0.25, 0.98) * work.size.y
			by.tube(
				[at - way * 0.08, at + way * high * 0.6, at + way * high],
				[0.026, 0.018, 0.006], 3, [0.9, 0.95, 1.0]
			)
