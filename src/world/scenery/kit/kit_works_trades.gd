class_name KitWorksTrades
extends RefCounted
## Work that was going on in the open yard when it stopped: a mason's bench
## under a canvas, a cart that was loaded and never pulled away, a block on its
## rollers with the crab winch that was drawing it. Each is as low as an animal
## reaches; the canvas slopes too steeply to be climbed.

const MODULES: Dictionary[StringName, Vector3] = {
	&"mason_tent": Vector3(3.3, 3.12, 2.7), &"cart_loaded": Vector3(3.7, 1.05, 1.5),
	&"block_rolled": Vector3(4.3, 1.05, 1.3),
}
## Sailcloth that was white once.
const SAILCLOTH: Color = Color(0.46, 0.43, 0.37)
const POLE: float = 0.055
const CANVAS_THICK: float = 0.06
## Points of the canvas across and down, and how deep it hangs between, m.
const ACROSS: int = 12
const DOWN: int = 7
const SAG: float = 0.085
## The mason's bench, and how far in front of the tent's middle it stands, m.
const BENCH: Vector3 = Vector3(2.0, 0.94, 0.86)
const BENCH_AT: float = 0.42
const BENCH_TOP: float = 0.62
## A cart's bed (KitCarts): its middle along the cart, how high, how it tips.
## Its load is no higher than one can climb from without getting onto a stack.
const BED: Vector3 = Vector3(-0.73, 0.78, 0.0)
const TIPPED: float = -0.15
const LOADED: Vector3 = Vector3(2.0, 1.05, 1.5)
const ROLLER: float = 0.085
const BLOCK: Vector3 = Vector3(2.3, 0.78, 1.1)
const WINCH: Vector3 = Vector3(1.2, 1.05, 1.2)


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"mason_tent": _tent(work)
		&"cart_loaded": _cart(work)
		&"block_rolled": _rolled(work)


## One sheet from a rail on two poles down to the ground behind, open to +z.
static func _tent(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	var high: float = work.size.y
	var head: Vector3 = Vector3(0.0, high - 0.12, half.z - 0.12)
	var foot: Vector3 = Vector3(0.0, 0.06, -half.z)
	for side: float in [-1.0, 1.0]:
		var x: float = side * (half.x - POLE)
		work.pole(Vector3(x, -0.3, head.z), Vector3(x, high, head.z), POLE, POLE * 0.9, Vector2.ZERO)
	work.pole(
		head + Vector3(-half.x - 0.05, 0.04, 0.0), head + Vector3(half.x + 0.05, 0.02, 0.0), 0.045,
		0.04, Vector2.ZERO, false
	)
	var up: Vector3 = (head - foot).normalized()
	var turn: Basis = Basis(Vector3.RIGHT, up.cross(Vector3.RIGHT), up)
	work.solid(
		(head + foot) * 0.5, Vector3(work.size.x, CANVAS_THICK, head.distance_to(foot)),
		KitWork.WOOD, turn
	)
	work.solid(Vector3(0.0, BENCH.y * 0.5, BENCH_AT), BENCH, KitWork.STONE)
	if work.is_drawn:
		_canvas(work, head, foot, turn.y)
		_bench(work)


static func _canvas(work: KitWork, head: Vector3, foot: Vector3, out: Vector3) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	by.tint = SAILCLOTH
	by.ash = work.ash * 0.4
	by.burn = 0.0
	var phase: float = by.rng.randf() * TAU
	var half: float = work.size.x * 0.5
	var rows: Array[PackedVector3Array] = []
	for row: int in DOWN + 1:
		var low: float = float(row) / DOWN
		var points: PackedVector3Array = PackedVector3Array()
		for column: int in ACROSS + 1:
			var share: float = float(column) / ACROSS
			var x: float = (share * 2.0 - 1.0) * half
			# It is laced to the rail and pegged at its foot, and hangs in between.
			var hangs: float = sin(low * PI) * (0.55 + 0.45 * sin(share * TAU * 2.0 + phase))
			var slack: float = (1.0 + sin(share * 17.0 + phase)) * 0.012 * (1.0 - low)
			var at: Vector3 = head.lerp(foot, low + slack) - out * SAG * hangs
			at.x = x * (1.0 - 0.03 * sin(low * PI))
			points.append(at)
		rows.append(points)
	var first: int = by.corner_count()
	by.skin(rows, true, [], Vector2(by.rng.randf(), by.rng.randf()) * 3.0)
	by.shade(first, func(at: Vector3) -> float:
		var share: float = at.y / head.y
		# Three breadths of cloth; rain has run down it and ash stands at its foot.
		var breadth: float = 0.1 * sin(floorf((at.x + half) / 1.1) * 9.7 + phase)
		var runs: float = 0.14 * sin(at.x * 9.0 + phase) * sin(at.x * 3.7 - phase)
		return (0.98 + breadth + runs) * lerpf(0.5, 1.0, smoothstep(0.0, 0.45, share))
	)


## A banker: a slab on two stone feet, on it the piece that was being cut, the
## board its outline was drawn from, a mallet, and crates and chips about it.
static func _bench(work: KitWork) -> void:
	var by: KitMesh = work.mesh(KitWork.DRESSED)
	by.burn = 0.0
	for side: float in [-1.0, 1.0]:
		by.tint = KitWorksTram.FRESH * 0.62
		KitWorksStone.block(by, Transform3D(
			Basis.IDENTITY, Vector3(side * 0.66, (BENCH_TOP - 0.14) * 0.5, BENCH_AT)
		), Vector3(0.34, BENCH_TOP - 0.14, 0.7))
	by.tint = KitWorksTram.FRESH * 0.74
	KitWorksStone.block(by, Transform3D(
		Basis.IDENTITY, Vector3(0.0, BENCH_TOP - 0.07, BENCH_AT)
	), Vector3(BENCH.x, 0.14, BENCH.z))
	# Half of it is moulded already, half of it is still square.
	by.tint = KitWorksTram.FRESH
	KitWorksStone.block(by, Transform3D(
		Basis(Vector3.UP, 0.05), Vector3(-0.34, (BENCH_TOP + BENCH.y) * 0.5, BENCH_AT)
	), Vector3(0.62, BENCH.y - BENCH_TOP, 0.5), true)
	for step: int in 3:
		KitWorksStone.block(by, Transform3D(Basis(Vector3.UP, 0.05), Vector3(
			0.24, BENCH_TOP + 0.05 + 0.1 * step, BENCH_AT - 0.03 * step
		)), Vector3(0.56, 0.1, 0.46 - 0.1 * step))
	work.beam(
		Vector3(0.72, BENCH_TOP + 0.05, BENCH_AT + 0.1), Vector3(0.86, BENCH_TOP + 0.05, BENCH_AT - 0.18),
		0.045, 0.045, Vector3.UP, Vector2.ZERO, false
	)
	work.pole(
		Vector3(0.68, BENCH_TOP, BENCH_AT + 0.18), Vector3(0.68, BENCH_TOP + 0.17, BENCH_AT + 0.18),
		0.075, 0.09, Vector2.ZERO, false, SceneryMaterials.TIMBER, 8
	)
	KitWorksGoods.crate(
		work, Vector3(-1.24, 0.0, -0.1), Vector3(0.52, 0.4, 0.7), 0.16, true
	)
	KitWorksGoods.coil(work, Vector3(1.2, 0.0, 0.1), 0.15, 0.24)
	by = work.mesh(KitWork.DRESSED)
	by.burn = 0.0
	for index: int in 9:
		by.tint = KitWorksTram.FRESH * by.rng.randf_range(0.6, 1.0)
		by.box(
			Vector3(by.rng.randf_range(-1.3, 1.3), 0.02, BENCH_AT + by.rng.randf_range(0.5, 0.9)),
			Vector3(by.rng.randf_range(0.08, 0.2), 0.05, by.rng.randf_range(0.06, 0.14)),
			Basis(Vector3.UP, by.rng.randf() * TAU), KitMesh.Cut.HEWN
		)


## A hand cart, loaded: cut stone, or sacks with a coil of rope on top.
static func _cart(work: KitWork) -> void:
	KitCarts.build(work, &"cart_small")
	work.solids.clear()
	work.solid(Vector3(BED.x, LOADED.y * 0.5, 0.0), LOADED, KitWork.WOOD)
	if not work.is_drawn:
		return
	var bed: Transform3D = Transform3D(Basis(Vector3.BACK, TIPPED), BED)
	if work.shape % 2 == 0:
		var by: KitMesh = work.mesh(KitWork.DRESSED)
		by.burn = 0.0
		for index: int in 6:
			var is_upper: bool = index >= 4
			by.tint = KitWorksTram.FRESH * by.rng.randf_range(0.7, 1.0)
			KitWorksStone.block(by, bed * Transform3D(
				Basis(Vector3.UP, by.rng.randf_range(-0.05, 0.05)), Vector3(
					(index % 2 - 0.5) * 0.92 + (0.18 if is_upper else -0.02),
					0.25 if is_upper else 0.08, 0.0 if is_upper else (index / 2 - 0.5) * 0.5
				)
			), Vector3(0.88, 0.16, 0.62 if is_upper else 0.47))
		return
	for index: int in 6:
		var by: KitMesh = work.mesh(KitWork.DRESSED)
		var x: float = [-0.56, 0.1, -0.5, 0.16, -0.36, 0.3][index]
		var z: float = [-0.26, -0.27, 0.27, 0.25, 0.02, -0.04][index]
		KitWorksGoods.sack(
			work, bed * Vector3(x, 0.0 if index < 4 else 0.14, z),
			Vector3(by.rng.randf_range(0.62, 0.74), 0.24 if index < 4 else 0.2, 0.5),
			by.rng.randf_range(-0.3, 0.3)
		)
	KitWorksGoods.coil(work, bed * Vector3(0.74, 0.0, 0.0), 0.24, 0.22)


## A squared block on four rollers over a run of planks, and the winch.
static func _rolled(work: KitWork) -> void:
	var half: float = work.size.x * 0.5
	var at: float = -half + BLOCK.x * 0.5
	var winch: float = half - WINCH.x * 0.5
	var top: float = 0.06 + ROLLER * 2.0 + BLOCK.y
	work.solid(Vector3(at, top * 0.5, 0.0), Vector3(BLOCK.x, top, BLOCK.z), KitWork.STONE)
	work.solid(Vector3(winch, WINCH.y * 0.5, 0.0), WINCH, KitWork.WOOD)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(-half - 0.1, 0.03, side * 0.34), Vector3(half - WINCH.x - 0.1, 0.03, side * 0.34),
			0.3, 0.06, Vector3.BACK, Vector2.ZERO, false
		)
	for x: float in [-0.92, -0.34, 0.25, 0.86]:
		var skew: float = work.rng.randf_range(-0.05, 0.05)
		work.pole(
			Vector3(at + x - skew, 0.06 + ROLLER, -0.72), Vector3(at + x + skew, 0.06 + ROLLER, 0.72),
			ROLLER, ROLLER, Vector2.ZERO, false, SceneryMaterials.TIMBER, 8
		)
	_winch(work, winch)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWork.DRESSED)
	by.tint = KitWorksTram.FRESH * 0.92
	by.burn = 0.0
	KitWorksStone.block(by, Transform3D(
		Basis.IDENTITY, Vector3(at, top - BLOCK.y * 0.5, 0.0)
	), BLOCK, true)
	var ropes: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	ropes.tint = KitWorksGoods.ROPE * 0.7
	ropes.burn = 0.0
	# Round the block, and from there to the drum.
	var z: float = BLOCK.z * 0.5 + 0.02
	var end: float = at + BLOCK.x * 0.5
	var back: float = at - BLOCK.x * 0.5 - 0.02
	ropes.tube([
		Vector3(end + 0.4, 0.46, 0.0), Vector3(end + 0.02, 0.45, -z), Vector3(back, 0.44, -z),
		Vector3(back, 0.44, z), Vector3(end + 0.02, 0.45, z), Vector3(end + 0.4, 0.46, 0.0),
	], [0.022, 0.022, 0.022, 0.022, 0.022, 0.022], 4)
	ropes.tube(
		[Vector3(end + 0.36, 0.46, 0.0), Vector3(winch - 0.14, 0.49, 0.05)], [0.022, 0.022], 4
	)


## Two frames of timber, the drum between them with its rope, a crank to either
## side and a toothed wheel.
static func _winch(work: KitWork, x: float) -> void:
	var half: Vector3 = WINCH * 0.5
	for side: float in [-1.0, 1.0]:
		var z: float = side * (half.z - 0.2)
		work.beam(
			Vector3(x - half.x, 0.07, z), Vector3(x + half.x, 0.07, z), 0.12, 0.14, Vector3.BACK,
			Vector2.ZERO, false
		)
		for lean: float in [-1.0, 1.0]:
			work.beam(
				Vector3(x + lean * (half.x - 0.1), 0.1, z), Vector3(x + lean * 0.07, WINCH.y, z), 0.09,
				0.13, Vector3.BACK, Vector2.ZERO, false
			)
		work.iron(
			Vector3(x, 0.8, z), Vector3(x, 0.8, side * (half.z - 0.03)), 0.05, 0.05, Vector3.RIGHT,
			false
		)
		work.iron(
			Vector3(x, 0.8, side * (half.z - 0.05)), Vector3(x + side * 0.24, 0.52, side * (half.z - 0.05)),
			0.05, 0.03, Vector3.BACK, false
		)
	work.pole(
		Vector3(x, 0.52, -half.z + 0.22), Vector3(x, 0.52, half.z - 0.22), 0.14, 0.14, Vector2.ZERO,
		false, SceneryMaterials.TIMBER, 10
	)
	if work.is_drawn:
		# The wheel, closed to both sides.
		var by: KitMesh = work.mesh(SceneryMaterials.IRON)
		var rim: Vector3 = Vector3(x, 0.52, -half.z + 0.24)
		var on: Vector3 = Vector3.BACK * 0.05
		by.tube([rim - on * 0.1, rim, rim + on, rim + on * 1.1], [0.02, 0.3, 0.3, 0.02], 14)
	for y: float in [0.1, 0.94]:
		work.beam(
			Vector3(x, y, -half.z + 0.16), Vector3(x, y, half.z - 0.16), 0.1, 0.1, Vector3.RIGHT,
			Vector2.ZERO, false
		)
