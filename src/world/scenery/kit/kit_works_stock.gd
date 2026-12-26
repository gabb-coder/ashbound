class_name KitWorksStock
extends RefCounted
## The works yard's own stone, ready to go: gate piers of whole blocks,
## blocks sawn or split and still waiting on their bearers, slabs in stacks.
## All of the one grey stone that its towers are built of.

const MODULES: Dictionary[StringName, Vector3] = {
	&"works_pier": Vector3(1.5, 6.0, 1.5), &"works_pier_broken": Vector3(1.4, 3.2, 1.4),
	&"works_block": Vector3(2.6, 0.9, 1.3), &"works_slabs": Vector3(2.4, 0.9, 1.3),
}
## Heights of a pier's courses, of its cap and of a slab, m.
const COURSE: Vector2 = Vector2(0.52, 0.82)
const CAP: Vector2 = Vector2(0.28, 0.07)
const SLAB: Vector2 = Vector2(0.11, 0.2)
## How far a slab may lie out of line with the one below, m.
const ASKEW: float = 0.035
const BEARER: float = 0.1
## A wedge's half hole every so far along the edge of a split block, m.
const HOLES: float = 0.31
const HOLE: Vector3 = Vector3(0.034, 0.19, 0.03)


static func build(work: KitWork, module: StringName) -> void:
	var size: Vector3 = work.size
	work.solid(Vector3.UP * (size.y * 0.5 - 0.1), size + Vector3.UP * 0.2, KitWork.STONE)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.24)
	if not work.is_drawn:
		return
	match module:
		&"works_pier": _pier(work, true)
		&"works_pier_broken": _pier(work, false)
		&"works_block": _block(work)
		&"works_slabs": _slabs(work)


## A block to a course, its foot wider, a cap over it. A broken one ends in
## half a course.
static func _pier(work: KitWork, is_whole: bool) -> void:
	var size: Vector3 = work.size
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	var top: float = size.y - (CAP.x if is_whole else 0.0)
	var y: float = -0.3
	while y < top - 0.02:
		var tall: float = by.rng.randf_range(COURSE.x, COURSE.y)
		if top - y - tall < COURSE.x * 0.6:
			tall = top - y
		var out: float = 0.12 if y < 0.0 else -0.02
		var wide: Vector3 = Vector3(size.x + out, tall - 0.014, size.z + out)
		var at: Vector3 = Vector3(0.0, y + tall * 0.5, 0.0)
		if not is_whole and y + tall > top - 0.02:
			# What the fall left of the last one.
			wide.x *= 0.62
			at.x = (size.x - wide.x) * 0.5
		KitWorksStone.colour(work, by, 0.66, work.soot(y / size.y))
		KitWorksStone.block(
			by, Transform3D(Basis(Vector3.UP, by.rng.randf_range(-0.012, 0.012)), at), wide
		)
		y += tall
	if is_whole:
		KitWorksStone.colour(work, by, 0.8, work.soot(1.0))
		KitWorksStone.block(
			by, Transform3D(Basis.IDENTITY, Vector3.UP * (size.y - CAP.x * 0.5)),
			Vector3(size.x + CAP.y * 2.0, CAP.x, size.z + CAP.y * 2.0)
		)


## Sawn flat, or split along a row of wedge holes and left rough.
static func _block(work: KitWork) -> void:
	var size: Vector3 = work.size
	_bearers(work)
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	var is_split: bool = by.rng.randf() < 0.5
	KitWorksStone.colour(work, by, 0.66, work.soot(0.2))
	KitWorksStone.block(
		by, Transform3D(
			Basis(Vector3.UP, by.rng.randf_range(-0.015, 0.015)),
			Vector3.UP * (size.y + BEARER) * 0.5
		), size - Vector3.UP * BEARER, is_split
	)
	if not is_split:
		return
	by.tint = Color.WHITE * 0.16
	var many: int = floori(size.x * 0.84 / HOLES)
	for index: int in many:
		by.box(
			Vector3(
				((index + 0.5) / many - 0.5) * size.x * 0.84, size.y - HOLE.y * 0.5 - 0.02,
				size.z * 0.5 - 0.004
			),
			HOLE, Basis.IDENTITY, KitMesh.Cut.SHARP
		)


static func _slabs(work: KitWork) -> void:
	var size: Vector3 = work.size
	_bearers(work)
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	var y: float = BEARER
	while y < size.y - 0.01:
		var thick: float = by.rng.randf_range(SLAB.x, SLAB.y)
		if size.y - y - thick < SLAB.x:
			thick = size.y - y
		KitWorksStone.colour(work, by, 0.6, work.soot(y / size.y))
		KitWorksStone.block(
			by, Transform3D(
				Basis(Vector3.UP, by.rng.randf_range(-0.02, 0.02)), Vector3(
					by.rng.randf_range(-ASKEW, ASKEW), y + thick * 0.5,
					by.rng.randf_range(-ASKEW, ASKEW)
				)
			), Vector3(size.x, thick - 0.012, size.z) - Vector3(0.04, 0.0, 0.04)
		)
		y += thick


## What it lies on, so that a sling goes under.
static func _bearers(work: KitWork) -> void:
	var half: float = work.size.z * 0.5 + 0.07
	for share: float in [-0.3, 0.3]:
		var x: float = work.size.x * share
		work.beam(
			Vector3(x, BEARER * 0.5, -half), Vector3(x, BEARER * 0.5, half), 0.14, BEARER + 0.02,
			Vector3.RIGHT, Vector2.ZERO, false
		)
