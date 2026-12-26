class_name KitWorksPlant
extends RefCounted
## What the works yard worked with: the frame saw over its last block, the
## platform the wagons were loaded from, lamp posts, stones that fell. All of
## it out of use, burnt or bent.

const MODULES: Dictionary[StringName, Vector3] = {
	&"saw_frame": Vector3(4.6, 3.4, 2.4), &"loading_dock": Vector3(9.0, 1.0, 3.2),
	&"lamp_post": Vector3(0.5, 4.4, 0.5),
	&"fallen_course": Vector3(2.4, 0.95, 1.3),
}
const POST: float = 0.24
const BLADES: int = 4
const BOARD: float = 0.26


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"saw_frame": _saw(work)
		&"loading_dock": _dock(work)
		&"lamp_post": _lamp(work)
		&"fallen_course": _fallen(work)


## Two trestles, a beam from one to the other, and the frame of blades still
## hanging in the cut it had made half way through a block.
static func _saw(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	var high: float = work.size.y
	var by_height: float = high - 0.15
	for side: float in [-1.0, 1.0]:
		var x: float = side * (half.x - POST)
		for way: float in [-1.0, 1.0]:
			work.beam(
				Vector3(x, -0.3, way * half.z * 0.82), Vector3(x, by_height, way * 0.16), POST, POST
			)
		work.beam(
			Vector3(
				x, high * 0.42, -half.z * 0.62
			), Vector3(x, high * 0.42, half.z * 0.62), 0.14, 0.18,
			Vector3.RIGHT
		)
	work.beam(
		Vector3(-half.x, high, 0.0), Vector3(half.x, high - 0.03, 0.0), 0.3, 0.3, Vector3.BACK,
		Vector2(work.burn * 0.5, minf(work.burn * 1.4, 1.0))
	)
	var block: Vector3 = Vector3(2.8, 0.95, 1.35)
	work.solid(Vector3.UP * (block.y * 0.5 - 0.1), block + Vector3.UP * 0.2, KitWork.STONE)
	for x: float in [-0.95, 0.95]:
		work.beam(
			Vector3(x, 0.09, -0.8), Vector3(x, 0.09, 0.8), 0.2, 0.2, Vector3.RIGHT, Vector2.ZERO,
			false
		)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	var slab: float = (block.z - 0.02 * BLADES) / (BLADES + 1)
	KitWorksStone.colour(work, by, 0.85)
	by.box(
		Vector3(0.0, 0.34, 0.0), Vector3(block.x, 0.42, block.z), Basis.IDENTITY, KitMesh.Cut.WORN
	)
	for cut: int in BLADES + 1:
		by.box(
			Vector3(0.0, 0.55 + 0.2, (cut + 0.5) * (slab + 0.02) - block.z * 0.5 - 0.01),
			Vector3(block.x, 0.4, slab), Basis.IDENTITY, KitMesh.Cut.WORN
		)
	var iron: KitMesh = work.mesh(SceneryMaterials.IRON)
	for blade: int in BLADES:
		var z: float = (blade + 1) * (slab + 0.02) - block.z * 0.5 - 0.01
		iron.tint = Color.WHITE * 0.7
		iron.box(
			Vector3(0.1, 0.78, z), Vector3(3.2, 0.11, 0.008), Basis(Vector3.BACK, 0.012),
			KitMesh.Cut.SHARP, true
		)
	for side: float in [-1.0, 1.0]:
		var x: float = side * 1.55 + 0.1
		work.beam(
			Vector3(x, 0.8, -0.66), Vector3(x, 0.8, 0.66), 0.12, 0.16, Vector3.RIGHT, Vector2.ZERO,
			false
		)
		for way: float in [-1.0, 1.0]:
			work.iron(
				Vector3(x, 0.86, way * 0.5), Vector3(x * 0.96, high - 0.15, way * 0.08), 0.025,
				0.025, Vector3.RIGHT, false
			)


## A platform of great stones with a timber deck, half of it burnt through,
## and the steps up to it at one end.
static func _dock(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.solid(
		Vector3.UP * (size.y - 0.5) * 0.5, Vector3(size.x, size.y + 0.5, size.z), KitWork.STONE
	)
	var step: Vector3 = Vector3(0.7, size.y * 0.55, size.z * 0.5)
	work.solid(
		Vector3((size.x + step.x) * 0.5, step.y * 0.5 - 0.1, 0.0), step + Vector3.UP * 0.2,
		KitWork.STONE
	)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3(0.2, 0.14, 0.2))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	KitWorksStone.colour(work, by, 0.8)
	KitWorksStone.block(
		by, Transform3D(Basis.IDENTITY, Vector3((size.x + step.x) * 0.5, step.y * 0.5, 0.0)), step
	)
	for index: int in 4:
		var face: Transform3D = KitWorksTowers.side(size, index)
		var half: float = (size.x if index % 2 == 0 else size.z) * 0.5
		var levels: PackedFloat32Array = [-0.2, size.y * 0.46, size.y - 0.17, size.y - 0.01]
		for row: int in 3:
			# The top course is a long, thin kerb that oversails.
			var ends: PackedFloat32Array = KitWorksStone.cuts(
				by.rng, -half - 0.02, half + 0.02, 1.9 if row == 2 else 1.2
			)
			for stone: int in ends.size() - 1:
				KitWorksStone.colour(work, by, 0.6, work.soot(row * 0.3))
				KitWorksStone.square(
					by, face, Vector2(ends[stone], levels[row]), Vector2(
						ends[stone + 1], levels[row + 1]
					),
					0.08 if row == 2 else by.rng.randf_range(0.01, 0.035)
				)
	by.tint = work.stone_tint * 0.34
	by.box(
		Vector3.UP * (size.y * 0.5 - 0.05), size - Vector3(0.06, 0.05, 0.06), Basis.IDENTITY,
		KitMesh.Cut.SHARP
	)
	var count: int = roundi(size.x / BOARD)
	for index: int in count:
		var share: float = float(index) / count
		var burnt: float = clampf(work.burn * 2.0 * (share - 0.25), 0.0, 1.0)
		if work.mesh(SceneryMaterials.TIMBER).rng.randf() < burnt * 0.75:
			continue
		var timber: KitMesh = work.mesh(SceneryMaterials.TIMBER)
		var long: float = (size.z - 0.5) * (1.0 - burnt * timber.rng.randf() * 0.7)
		timber.tint = Color.WHITE * timber.rng.randf_range(0.6, 0.95)
		timber.burn = burnt
		timber.box(
			Vector3(
				(share - 0.5) * size.x + BOARD * 0.5, size.y + 0.01, (long - size.z + 0.5) * 0.5
			),
			Vector3(BOARD - 0.015, 0.05, long),
			Basis(Vector3.UP, timber.rng.randf_range(-0.012, 0.012)), KitMesh.Cut.WORN, true,
			KitPhoto.board(timber.rng, BOARD, long)
		)


## Cast iron, leaning, the glass out of its lantern long ago. It gives no
## light.
static func _lamp(work: KitWork) -> void:
	var lean: Vector3 = Vector3(
		work.rng.randf_range(-0.09, 0.09), 1.0, work.rng.randf_range(-0.09, 0.09)
	).normalized()
	var high: float = work.size.y
	work.pole(
		Vector3.DOWN * 0.3, lean * (high - 0.55), 0.075, 0.045, Vector2.ZERO, true,
		SceneryMaterials.IRON, 8
	)
	work.pole(
		Vector3.DOWN * 0.3, lean * 0.7, 0.11, 0.09, Vector2.ZERO, false, SceneryMaterials.IRON, 8
	)
	work.dressed(Vector3(0.0, 0.0, 0.0), Vector3(0.62, 0.3, 0.62), Basis(Vector3.UP, 0.3), false)
	work.solid(
		lean * (high - 0.27), Vector3(0.34, 0.62, 0.34), KitWork.METAL,
		Basis(Quaternion(Vector3.UP, lean))
	)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.IRON)
	var turn: Basis = Basis(Quaternion(Vector3.UP, lean))
	var foot: Vector3 = lean * (high - 0.55)
	by.tint = Color.WHITE * 0.5
	by.box(foot, Vector3(0.16, 0.05, 0.16), turn, KitMesh.Cut.WORN, true)
	by.box(
		foot + turn * Vector3(0.0, -0.3, 0.0), Vector3(0.27, 0.03, 0.03), turn, KitMesh.Cut.WORN,
		true
	)
	for corner: int in 4:
		var out: Vector3 = Vector3(
			1.0 if corner % 2 == 0 else -1.0, 0.0, 1.0 if corner < 2 else -1.0
		)
		work.iron(
			foot + turn * (out * 0.08), foot + turn * (out * 0.15 + Vector3.UP * 0.4), 0.018, 0.018,
			Vector3.RIGHT, false
		)
	by.box(
		foot + turn * Vector3(0.0, 0.42, 0.0), Vector3(0.36, 0.03, 0.36), turn, KitMesh.Cut.WORN,
		true
	)
	by.box(
		foot + turn * Vector3(0.0, 0.5, 0.0), Vector3(0.18, 0.14, 0.18), turn, KitMesh.Cut.WORN,
		true
	)


## Stones that came down together and still lie in their mortar, a smaller one
## on them.
static func _fallen(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.solid(Vector3.UP * (size.y * 0.5 - 0.1), size + Vector3.UP * 0.2, KitWork.STONE)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3(0.2, 0.2, 0.2))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	var split: float = by.rng.randf_range(-0.12, 0.12) * size.x
	for part: Vector2 in [Vector2(-size.x * 0.5, split), Vector2(split, size.x * 0.5)]:
		KitWorksStone.colour(work, by, 0.6, work.soot(0.4))
		KitWorksStone.block(
			by, Transform3D(
				Basis.from_euler(Vector3(
					by.rng.randf_range(-0.03, 0.03), by.rng.randf_range(-0.03, 0.03),
					by.rng.randf_range(-0.03, 0.03)
				)), Vector3((part.x + part.y) * 0.5, size.y * 0.5 - 0.08, 0.0)
			), Vector3(part.y - part.x - 0.02, size.y + 0.12, size.z), true
		)
