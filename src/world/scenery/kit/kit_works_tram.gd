class_name KitWorksTram
extends RefCounted
## The works' own narrow tramway: low wagons with sawn stone on them or
## tipped over, rails let into the ground, a turntable, a buffer. Wagons run
## along x and are no higher than an animal reaches, so nobody is safe on one.

const MODULES: Dictionary[StringName, Vector3] = {
	&"tram_low": Vector3(3.6, 0.9, 1.6), &"tram_tipped": Vector3(3.6, 0.9, 1.6),
	&"tram_rails": Vector3(9.0, 0.17, 1.4),
	&"tram_turntable": Vector3(5.0, 0.15, 5.0), &"tram_buffer": Vector3(1.4, 0.95, 1.7),
}
## Half of what lies between the rails, and a wheel, m.
const GAUGE: float = 0.38
const WHEEL: float = 0.21
const SLEEPER: Vector3 = Vector3(0.22, 0.08, 1.3)
## Stone that was cut and never saw the weather.
const FRESH: Color = Color(0.62, 0.6, 0.56)


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"tram_low": _low(work)
		&"tram_tipped": _tipped(work)
		&"tram_rails": _rails(work)
		&"tram_turntable": _turntable(work)
		&"tram_buffer": _buffer(work)


## Four wheels on two axles, `apart` m from the middle, and the frame on them.
static func running_gear(work: KitWork, up: float, apart: float) -> void:
	var half: Vector3 = work.size * 0.5
	for x: float in [-apart, apart]:
		work.pole(
			Vector3(x, up + WHEEL, -GAUGE - 0.12), Vector3(x, up + WHEEL, GAUGE + 0.12), 0.04, 0.04,
			Vector2.ZERO, false, SceneryMaterials.IRON, 6
		)
		for z: float in [-1.0, 1.0]:
			work.pole(
				Vector3(x, up + WHEEL, z * GAUGE), Vector3(x, up + WHEEL, z * (GAUGE + 0.07)),
				WHEEL, WHEEL * 0.94, Vector2.ZERO, false, SceneryMaterials.IRON, 10
			)
	for z: float in [-1.0, 1.0]:
		work.beam(
			Vector3(-half.x + 0.06, up + 0.46, z * (half.z - 0.24)),
			Vector3(half.x - 0.06, up + 0.46, z * (half.z - 0.24)), 0.13, 0.17, Vector3.BACK,
			Vector2.ZERO, false
		)
	for x: float in [-half.x + 0.08, 0.0, half.x - 0.08]:
		work.beam(
			Vector3(x, up + 0.46, -half.z + 0.1), Vector3(x, up + 0.46, half.z - 0.1), 0.15, 0.17,
			Vector3.RIGHT, Vector2.ZERO, false
		)
	for x: float in [-1.0, 1.0]:
		work.iron(
			Vector3(x * (half.x - 0.05), up + 0.46, 0.0), Vector3(x * (half.x + 0.05), up + 0.46, 0.0),
			0.16, 0.12, Vector3.UP, false
		)


## Stone on a bare deck, chained down: pale slabs that were to go out next.
static func _low(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.solid(Vector3.UP * size.y * 0.5, size, KitWork.STONE)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.16)
	if not work.is_drawn:
		return
	running_gear(work, 0.0, 1.0)
	var y: float = 0.55
	var by: KitMesh = work.mesh(KitWork.DRESSED)
	for slab: int in 3:
		var thick: float = (size.y - 0.55) / 3.0
		var cut: float = by.rng.randf_range(-0.5, 0.5)
		for part: Vector2 in [Vector2(-size.x * 0.5 + 0.12, cut), Vector2(cut, size.x * 0.5 - 0.12)]:
			by.tint = FRESH * by.rng.randf_range(0.72, 1.0)
			by.burn = 0.0
			KitWorksStone.block(by, Transform3D(
				Basis(Vector3.UP, by.rng.randf_range(-0.012, 0.012)),
				Vector3((part.x + part.y) * 0.5, y + thick * 0.5, by.rng.randf_range(-0.04, 0.04))
			), Vector3(part.y - part.x - 0.03, thick - 0.008, size.z - 0.2))
		y += thick
	for x: float in [-1.0, 0.95]:
		for side: float in [-1.0, 1.0]:
			work.iron(
				Vector3(x, 0.5, side * (size.z * 0.5 - 0.02)),
				Vector3(x, size.y, side * (size.z * 0.5 - 0.08)), 0.05, 0.02, Vector3.RIGHT, false
			)


## Off the rails and on its back, its wheels in the air.
static func _tipped(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.solid(Vector3.UP * size.y * 0.5, size, KitWork.WOOD)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.16)
	if not work.is_drawn:
		return
	running_gear(work, size.y - WHEEL * 2.0, 1.0)
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	for index: int in 8:
		by.tint = Color.WHITE * by.rng.randf_range(0.6, 1.0)
		by.box(
			Vector3(0.0, size.y * 0.42 + 0.05, (index / 7.0 - 0.5) * (size.z - 0.2)),
			Vector3(size.x - 0.1, 0.06, 0.19), Basis.IDENTITY, KitMesh.Cut.WORN, true,
			KitPhoto.board(by.rng, 0.19, size.x)
		)
	for index: int in 3:
		KitWorksStone.colour(work, by, 0.7)
		by = work.mesh(KitWork.DRESSED)
		by.tint = FRESH * by.rng.randf_range(0.7, 1.0)
		KitWorksStone.block(by, Transform3D(
			Basis(Vector3.UP, index * 0.12), Vector3((index - 1) * 1.05, 0.16, 0.0)
		), Vector3(0.95, 0.34, size.z - 0.3))


## Two rails on their sleepers, flush enough to be walked over. A sleeper here
## and there has burnt out.
static func _rails(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.reach(Vector3.UP * size.y * 0.5, size)
	if not work.is_drawn:
		return
	var count: int = maxi(roundi(size.x / 0.85), 1)
	for index: int in count:
		var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
		if by.rng.randf() < 0.14:
			continue
		by.tint = Color.WHITE * by.rng.randf_range(0.3, 0.62)
		by.box(
			Vector3(((index + 0.5) / count - 0.5) * size.x, SLEEPER.y * 0.4, 0.0), SLEEPER,
			Basis(Vector3.UP, by.rng.randf_range(-0.06, 0.06)), KitMesh.Cut.WORN
		)
	for side: float in [-1.0, 1.0]:
		work.iron(
			Vector3(-size.x * 0.5, size.y - 0.045, side * GAUGE),
			Vector3(size.x * 0.5, size.y - 0.045, side * GAUGE), 0.055, 0.09, Vector3.BACK, false
		)


## A round deck in a rim of stone, two tracks across it.
static func _turntable(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.reach(Vector3.UP * size.y * 0.5, size)
	if not work.is_drawn:
		return
	var out: float = size.x * 0.5
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	for stone: int in 18:
		var turn: Basis = Basis(Vector3.UP, TAU * stone / 18.0)
		KitWorksStone.colour(work, by, 0.6)
		by.box(
			turn * Vector3(0.0, size.y * 0.3, out - 0.2), Vector3(TAU * out / 18.0 - 0.05, 0.12, 0.34),
			turn, KitMesh.Cut.WORN
		)
	var boards: int = 16
	for index: int in boards:
		var z: float = ((index + 0.5) / boards - 0.5) * (out - 0.42) * 2.0
		var long: float = 2.0 * sqrt((out - 0.42) * (out - 0.42) - z * z)
		by = work.mesh(SceneryMaterials.TIMBER)
		by.tint = Color.WHITE * by.rng.randf_range(0.42, 0.8)
		by.box(
			Vector3(0.0, 0.05, z), Vector3(long, 0.06, (out - 0.42) * 2.0 / boards - 0.02),
			Basis.IDENTITY, KitMesh.Cut.WORN, false, KitPhoto.board(by.rng, 0.24, long)
		)
	for turn: Basis in [Basis.IDENTITY, Basis(Vector3.UP, PI * 0.5)]:
		for side: float in [-1.0, 1.0]:
			work.iron(
				turn * Vector3(-out + 0.5, size.y - 0.04, side * GAUGE),
				turn * Vector3(out - 0.5, size.y - 0.04, side * GAUGE), 0.055, 0.08, turn.z, false
			)


## Where a track ends: two raked posts and a beam, stone heaped behind it.
static func _buffer(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.solid(Vector3.UP * size.y * 0.5, size, KitWork.WOOD)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.16)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(size.x * 0.5 - 0.12, -0.2, side * 0.5),
			Vector3(size.x * 0.5 - 0.14, size.y - 0.03, side * 0.5),
			0.2, 0.2, Vector3.RIGHT, Vector2.ZERO, false
		)
		work.beam(
			Vector3(-size.x * 0.5 + 0.05, 0.0, side * 0.5),
			Vector3(size.x * 0.5 - 0.2, size.y - 0.2, side * 0.5),
			0.16, 0.16, Vector3.BACK, Vector2.ZERO, false
		)
	work.beam(
		Vector3(size.x * 0.5 - 0.1, size.y - 0.2, -size.z * 0.5),
		Vector3(size.x * 0.5 - 0.1, size.y - 0.2, size.z * 0.5), 0.2, 0.3, Vector3.RIGHT,
		Vector2.ZERO, false
	)
