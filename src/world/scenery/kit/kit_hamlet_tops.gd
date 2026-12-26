class_name KitHamletTops
extends RefCounted
## What stands out against the sky over a house: the stones of its ridge, its
## short chimney, and the stepped gable of a hall.

const MODULES: Dictionary[StringName, Vector3] = {
	&"roof_ridge": Vector3(6.95, 0.2, 0.4), &"gable_stepped": Vector3(6.9, 4.2, 0.6),
	&"chimney_short": Vector3(0.95, 1.7, 0.7),
}
const RAISED: Array[StringName] = [&"roof_ridge", &"gable_stepped", &"chimney_short"]


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"roof_ridge": _ridge(work)
		&"gable_stepped": _stepped(work)
		&"chimney_short": _chimney(work)


## Bent stones along the ridge, not all of them straight any more.
static func _ridge(work: KitWork) -> void:
	var half: float = work.size.x * 0.5
	work.solid(Vector3(0.0, 0.08, 0.0), Vector3(work.size.x, 0.32, 0.3), KitWork.STONE)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	var x: float = -half
	while x < half - 0.05:
		var long: float = minf(by.rng.randf_range(0.5, 0.75), half - x)
		work.stone(
			Vector3(x + long * 0.5, 0.08 + by.rng.randf_range(-0.03, 0.03), 0.0),
			Vector3(long * 0.97, 0.26, 0.26),
			Basis(Vector3.RIGHT, PI * 0.25) * Basis(Vector3.UP, by.rng.randf_range(-0.03, 0.03))
		)
		x += long


## A gable that goes up in steps to a block on its top: a hall's. `size`: how
## wide its foot is, how high and thick it is.
static func _stepped(work: KitWork) -> void:
	var steps: int = maxi(roundi(work.size.y / 0.75), 3)
	var tall: float = work.size.y / steps
	for step: int in steps:
		var wide: float = work.size.x * (1.0 - float(step) / (steps + 0.6))
		var y: float = step * tall
		work.solid(
			Vector3(0.0, y + tall * 0.5, 0.0), Vector3(wide, tall, work.size.z), KitWork.STONE
		)
		if not work.is_drawn:
			continue
		KitHamletBay.faces(
			work, Transform3D.IDENTITY, wide, y, y + tall, Rect2(), 3.0 - wide * 0.5,
			work.size.z, false, 1.5
		)
		var next: float = work.size.x * (1.0 - float(step + 1) / (steps + 0.6))
		var ledge: float = (wide - next) * 0.5 if step < steps - 1 else wide * 0.5
		for side: float in [-1.0, 1.0]:
			work.dressed(
				Vector3(side * (wide - ledge) * 0.5, y + tall, 0.0),
				Vector3(ledge + 0.08, 0.12, work.size.z + 0.12), Basis.IDENTITY, false, true
			)


## A chimney no higher than a person above the ridge, cold for years, its pots
## gone. Its foot sits astride the top of a gable.
static func _chimney(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.solid(Vector3(0.0, size.y * 0.5, 0.0), size, KitWork.STONE)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	by.tint = work.stone_tint * 0.82
	by.burn = work.soot(1.2)
	by.box(Vector3(0.0, size.y * 0.5, 0.0), size)
	for level: float in [size.y - 0.42, size.y - 0.06]:
		work.dressed(
			Vector3(0.0, level, 0.0), Vector3(size.x + 0.12, 0.13, size.z + 0.12),
			Basis(Vector3.UP, 0.02), false, true
		)
