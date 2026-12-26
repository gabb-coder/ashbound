class_name KitWorksLoads
extends RefCounted
## Goods of the works yard that stand open: barrels three high on planks,
## baulks laid up to season, and what was being packed when it stopped. Each is
## one box: as high as nobody climbs, or as low as an animal reaches.

const MODULES: Dictionary[StringName, Vector3] = {
	&"barrels_high": Vector3(2.25, 2.85, 1.5), &"baulk_stack": Vector3(4.6, 2.85, 1.7),
	&"goods_low": Vector3(3.4, 0.95, 1.9),
}
const TIERS: int = 3
const PLANK: float = 0.05
const LAYERS: int = 8
const ACROSS: int = 5
const STICKER: float = 0.045


static func build(work: KitWork, module: StringName) -> void:
	var size: Vector3 = work.size
	work.solid(Vector3.UP * size.y * 0.5, size, KitWork.WOOD)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.18)
	if not work.is_drawn:
		return
	match module:
		&"barrels_high": _barrels(work)
		&"baulk_stack": _baulks(work)
		&"goods_low": _goods(work)


## Three tiers, planks between them. No two barrels are of one age.
static func _barrels(work: KitWork) -> void:
	var size: Vector3 = work.size
	var many: Vector2i = Vector2i(roundi(size.x / 0.75), roundi(size.z / 0.75))
	var tall: float = (size.y - PLANK * (TIERS - 1)) / TIERS
	var out: float = minf(size.x / many.x, size.z / many.y) * 0.5
	for tier: int in TIERS:
		var foot: float = tier * (tall + PLANK)
		for index: int in many.x * many.y:
			var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
			var stray: float = 0.02 if tier < TIERS - 1 else 0.045
			KitWorksGoods.barrel(work, Vector3(
				((index % many.x + 0.5) / many.x - 0.5) * size.x + by.rng.randf_range(-stray, stray),
				foot,
				((index / many.x + 0.5) / many.y - 0.5) * size.z + by.rng.randf_range(-stray, stray)
			), tall, out, tier == TIERS - 1)
		if tier == TIERS - 1:
			continue
		var boards: KitMesh = work.mesh(SceneryMaterials.TIMBER)
		for board: int in 4:
			boards.tint = Color.WHITE * boards.rng.randf_range(0.5, 0.95)
			boards.box(
				Vector3(
					boards.rng.randf_range(-0.05, 0.05), foot + tall + PLANK * 0.5,
					((board + 0.5) / 4.0 - 0.5) * (size.z - 0.1)
				),
				Vector3(size.x + 0.06, PLANK, 0.25), Basis.IDENTITY, KitMesh.Cut.WORN, true,
				KitPhoto.board(boards.rng, 0.25, size.x)
			)


## Squared timber, laths between the layers so that air gets through; old
## tarred ones and new ones, some cut short.
static func _baulks(work: KitWork) -> void:
	var size: Vector3 = work.size
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	var layer: float = size.y / LAYERS
	for up: int in LAYERS:
		for x: float in [-0.36, 0.02, 0.37]:
			by.tint = Color.WHITE * by.rng.randf_range(0.5, 0.8)
			by.burn = 0.0
			by.box(
				Vector3(x * size.x, up * layer + STICKER * 0.5, 0.0),
				Vector3(0.07, STICKER, size.z + by.rng.randf_range(0.0, 0.12)), Basis.IDENTITY,
				KitMesh.Cut.WORN
			)
		for index: int in ACROSS:
			var is_tarred: bool = by.rng.randf() < 0.3
			by.tint = Color.WHITE * (
				by.rng.randf_range(0.22, 0.36) if is_tarred else by.rng.randf_range(0.7, 1.35)
			)
			by.burn = work.burn * by.rng.randf_range(0.0, 0.8)
			var short: float = 0.7 if by.rng.randf() < 0.12 and up > 0 else 0.0
			var long: float = size.x - 0.12 - short
			var wide: float = size.z / ACROSS
			by.box(
				Vector3(
					by.rng.randf_range(-0.1, 0.1) + short * 0.5 * (1.0 if index % 2 == 0 else -1.0),
					(up + 0.5) * layer + STICKER * 0.5,
					((index + 0.5) / ACROSS - 0.5) * size.z
				),
				Vector3(long, layer - STICKER, wide - 0.025),
				Basis(Vector3.UP, by.rng.randf_range(-0.006, 0.006)), KitMesh.Cut.WORN, true,
				KitPhoto.board(by.rng, wide, long)
			)


## What was being packed: crates open and shut, barrels, rope, sacks, a cut
## stone that was to go in next. Four ways of it.
static func _goods(work: KitWork) -> void:
	var size: Vector3 = work.size
	var half: Vector3 = size * 0.5
	var way: float = 1.0 if work.shape % 2 == 0 else -1.0
	var rng: RandomNumberGenerator = work.mesh(SceneryMaterials.TIMBER).rng
	KitWorksGoods.crate(
		work, Vector3(way * -(half.x - 0.6), 0.0, -half.z + 0.5), Vector3(1.2, size.y, 0.98), 0.0,
		work.shape % 4 < 2
	)
	KitWorksGoods.crate(
		work, Vector3(way * -(half.x - 0.5), 0.0, half.z - 0.42), Vector3(0.92, 0.72, 0.8),
		rng.randf_range(-0.06, 0.06), work.shape % 4 >= 2
	)
	KitWorksGoods.lid(
		work, Vector3(way * -(half.x - 1.32), 0.46, half.z - 0.48), Vector2(0.9, 0.86),
		way * PI * 0.5, 1.25
	)
	for spot: Vector2 in [Vector2(-0.24, -0.56), Vector2(0.44, -0.6), Vector2(1.32, 0.52)]:
		KitWorksGoods.barrel(
			work, Vector3(way * spot.x, 0.0, spot.y), rng.randf_range(0.84, 0.95), 0.34
		)
	if work.shape % 3 == 0:
		var by: KitMesh = work.mesh(KitWork.DRESSED)
		by.tint = KitWorksTram.FRESH * by.rng.randf_range(0.7, 0.9)
		by.burn = 0.0
		KitWorksStone.block(by, Transform3D(
			Basis(Vector3.UP, 0.08), Vector3(way * 1.2, 0.36, -half.z + 0.44)
		), Vector3(0.9, 0.72, 0.8))
	else:
		# Thrown down one across the other, not laid like bricks.
		for index: int in 3:
			KitWorksGoods.sack(
				work, Vector3(
					way * 1.18 + rng.randf_range(-0.07, 0.07), 0.23 * index,
					-half.z + 0.45 + rng.randf_range(-0.05, 0.06)
				),
				Vector3(0.88, 0.32, 0.62), (index % 2) * PI + rng.randf_range(-0.5, 0.5),
				0.05 if index > 0 else 0.0
			)
	KitWorksGoods.coil(work, Vector3(way * 0.42, 0.0, 0.52), 0.42, 0.38)
	if work.shape % 2 == 0:
		KitWorksGoods.coil(work, Vector3(way * -0.3, 0.0, 0.46), 0.2, 0.3)
