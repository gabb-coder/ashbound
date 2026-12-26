class_name KitLinesFallen
extends RefCounted
## Where an arch of the viaduct (KitLinesViaduct) has come down: a pier that
## stands alone, and the heap in the hollow below.

const WIDE: float = KitLinesViaduct.WIDE
const PIER: float = KitLinesViaduct.PIER
const MODULES: Dictionary[StringName, Vector3] = {
	&"viaduct_stump": Vector3(2.0, 6.0, WIDE), &"viaduct_fall": Vector3(6.4, 0.95, 5.2),
}
const RAISED: Array[StringName] = []
## What lies as it fell gives a little.
const SOFT: Array[StringName] = [&"viaduct_fall"]


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"viaduct_stump": _stump(work)
		&"viaduct_fall": _fall(work)


## A pier that has lost both its arches and its head with them.
static func _stump(work: KitWork) -> void:
	var high: float = work.size.y
	KitLinesViaduct.block(work, -PIER, PIER, high - 0.9)
	for part: int in 2:
		var side: float = -1.0 if part == 0 else 1.0
		var top: float = high - 0.9 * part * work.rng.randf_range(0.2, 0.9)
		var measure: Vector3 = Vector3(PIER * 2.0, top - high + 1.0, WIDE * 0.5)
		var middle: Vector3 = Vector3(0.0, (top + high - 1.0) * 0.5, side * WIDE * 0.25)
		work.solid(middle, measure, KitWork.STONE)
		if work.is_drawn:
			KitLinesViaduct.masonry(work).box(middle, measure, Basis.IDENTITY, KitMesh.Cut.WORN)
	work.dressed(
		Vector3(0.0, (0.9 - KitWork.FOUNDATION) * 0.5, 0.0),
		Vector3(PIER * 2.0 + 0.14, 0.9 + KitWork.FOUNDATION, WIDE + 0.14)
	)


## What an arch is once it lies in the hollow: a heap, with wedge stones still
## hanging together in it.
static func _fall(work: KitWork) -> void:
	KitRubble.heap(work, Vector3.ZERO, Vector3(work.size.x, work.size.y * 0.72, work.size.z), 0.5)
	for piece: int in 5:
		var angle: float = work.rng.randf() * TAU
		var at: Vector3 = Vector3(cos(angle) * work.size.x * 0.24, 0.2, sin(angle) * work.size.z * 0.24)
		work.dressed(
			at, Vector3(1.3, 0.62, 0.86) * work.rng.randf_range(0.8, 1.1),
			Basis.from_euler(Vector3(
				work.rng.randf_range(-0.2, 0.2), angle * 1.7, work.rng.randf_range(-0.2, 0.2)
			))
		)
