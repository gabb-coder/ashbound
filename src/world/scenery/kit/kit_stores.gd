class_name KitStores
extends RefCounted
## Things that held things: crates and sacks; and benches to work or sit at.

const MODULES: Dictionary[StringName, Vector3] = {
	&"crate": Vector3(0.9, 0.7, 0.7), &"crate_broken": Vector3(0.9, 0.7, 0.7),
	&"sacks": Vector3(1.4, 0.6, 0.9), &"sacks_burst": Vector3(1.6, 0.26, 1.1),
	&"bench": Vector3(1.9, 0.85, 0.7), &"bench_low": Vector3(1.7, 0.5, 0.36),
}
const RAISED: Array[StringName] = []
const JUTE: Color = Color(0.34, 0.27, 0.19)


static func build(work: KitWork, module: StringName) -> void:
	work.fittings = SceneryMaterials.TIMBER
	match module:
		&"crate", &"crate_broken": _crate(work, module == &"crate_broken")
		&"sacks": _sacks(work)
		&"sacks_burst": _sacks_burst(work)
		&"bench": _bench(work)
		&"bench_low": _bench_low(work)


## Boards on corner posts. A broken one has a side out and its lid off.
static func _crate(work: KitWork, is_broken: bool) -> void:
	var half: Vector3 = work.size * 0.5
	work.solid(Vector3(0.0, half.y, 0.0), work.size, KitWork.WOOD)
	var boards: int = maxi(roundi(work.size.y / 0.17), 2)
	for board: int in boards:
		var y: float = (board + 0.5) / boards * work.size.y
		var wide: float = work.size.y / boards - 0.015
		for side: float in [-1.0, 1.0]:
			var is_out: bool = is_broken and side > 0.0 and board > 0
			if not is_out:
				work.beam(
					Vector3(-half.x, y, side * half.z), Vector3(half.x, y, side * half.z), wide,
					0.022, Vector3.UP, Vector2(-1.0, -1.0), false
				)
			work.beam(
				Vector3(side * half.x, y, -half.z), Vector3(side * half.x, y, half.z), wide, 0.022,
				Vector3.UP, Vector2(-1.0, -1.0), false
			)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			work.beam(
				Vector3(x * (half.x + 0.02), 0.0, z * (half.z + 0.02)),
				Vector3(x * (half.x + 0.02), work.size.y, z * (half.z + 0.02)), 0.06, 0.03,
				Vector3.RIGHT, Vector2(-1.0, -1.0), false
			)
	work.beam(
		Vector3(-half.x, 0.03, 0.0), Vector3(half.x, 0.03, 0.0), work.size.z - 0.03, 0.03,
		Vector3.BACK, Vector2(-1.0, -1.0), false
	)
	if is_broken:
		work.beam(
			Vector3(-half.x * 0.6, 0.03, half.z + 0.32), Vector3(half.x * 0.8, 0.06, half.z + 0.5),
			0.16, 0.022, Vector3.BACK, Vector2(work.burn, 0.95), false
		)
		KitGround.bank(
			work, Vector3(0.0, 0.05, 0.05), Vector3(work.size.x * 0.85, 0.3, work.size.z * 0.95)
		)
		return
	for board: int in 4:
		var z: float = ((board + 0.5) / 4.0 - 0.5) * work.size.z
		work.beam(
			Vector3(-half.x, work.size.y, z), Vector3(half.x, work.size.y, z),
			work.size.z / 4.0 - 0.012, 0.022, Vector3.BACK, Vector2(-1.0, -1.0), false
		)


## One full sack, lying: fat in the middle, its corners pulled to ears.
static func _sack(work: KitWork, at: Transform3D, measure: Vector3) -> void:
	work.reach(at.origin, measure, at.basis)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	by.tint = JUTE * by.rng.randf_range(0.7, 1.05)
	by.burn = work.burn * by.rng.randf_range(0.0, 0.6)
	var rows: Array[PackedVector3Array] = []
	for row: int in 7:
		var along: float = row / 6.0 * 2.0 - 1.0
		var fat: float = pow(maxf(1.0 - pow(absf(along), 3.2), 0.0), 0.5)
		var points: PackedVector3Array = PackedVector3Array()
		for corner: int in 11:
			var angle: float = TAU * corner / 10.0
			var side: Vector2 = Vector2(cos(angle), sin(angle))
			var flat: float = maxf(fat, 0.16)
			points.append(
				at * Vector3(
					along * measure.x * 0.5,
					signf(side.y) * pow(absf(side.y), 0.8) * measure.y * 0.5 * maxf(fat, 0.05),
					side.x * measure.z * 0.5 * lerpf(1.0, flat, 0.45) * (
						1.0 + 0.05 * sin(angle * 3.0 + row)
					)
				)
			)
		rows.append(points)
	by.skin(rows)


static func _sacks(work: KitWork) -> void:
	work.solid(
		Vector3(0.0, (work.size.y - 0.06) * 0.5, 0.0),
		Vector3(work.size.x * 0.88, work.size.y - 0.06, work.size.z * 0.86), KitWork.DIRT
	)
	var tall: float = work.size.y / 2.6
	for index: int in 5:
		var layer: int = index / 3 if index < 4 else 2
		if index == 3:
			layer = 1
		var x: float = [-0.24, 0.22, 0.0, 0.05, -0.1][index] * work.size.x
		var z: float = [0.2, 0.24, -0.24, -0.02, 0.05][index] * work.size.z
		var turn: Basis = Basis(
			Vector3.UP, work.rng.randf_range(-0.2, 0.2) + (0.0 if index != 2 else 0.1)
		) * Basis(Vector3.BACK, work.rng.randf_range(-0.05, 0.05))
		_sack(
			work, Transform3D(turn, Vector3(x, (layer * 0.84 + 0.48) * tall, z)),
			Vector3(work.size.x * (0.56 if index != 2 else 0.8), tall, work.size.z * 0.5)
		)


static func _sacks_burst(work: KitWork) -> void:
	KitGround.bank(
		work, Vector3(0.2, 0.0, 0.1), Vector3(work.size.x * 0.8, 0.13, work.size.z * 0.9)
	)
	_sack(
		work, Transform3D(Basis(Vector3.UP, 0.4), Vector3(-0.3, 0.1, -0.1)),
		Vector3(0.8, 0.24, 0.46)
	)
	_sack(
		work, Transform3D(Basis(Vector3.UP, -0.9), Vector3(0.42, 0.06, 0.14)),
		Vector3(0.74, 0.14, 0.5)
	)


## A joiner's bench: a thick top on two trestles, its vice at one end.
static func _bench(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	work.solid(Vector3(0.0, work.size.y * 0.5, 0.0), work.size, KitWork.WOOD)
	for z: float in [-0.5, 0.5]:
		work.beam(
			Vector3(-half.x, work.size.y - 0.05, z * half.z),
			Vector3(half.x, work.size.y - 0.05, z * half.z), half.z - 0.015, 0.09, Vector3.BACK,
			Vector2(work.burn * 0.5, work.burn), false
		)
	for x: float in [-0.78, 0.78]:
		for z: float in [-0.82, 0.82]:
			work.beam(
				Vector3(x * half.x, 0.0, z * half.z),
				Vector3(x * half.x, work.size.y - 0.08, z * half.z * 0.9), 0.1, 0.1, Vector3.RIGHT,
				Vector2(-1.0, -1.0), false
			)
		work.beam(
			Vector3(x * half.x, 0.26, -half.z * 0.8), Vector3(x * half.x, 0.26, half.z * 0.8), 0.09,
			0.06, Vector3.UP, Vector2(-1.0, -1.0), false
		)
	work.beam(
		Vector3(-half.x * 0.78, 0.26, 0.0), Vector3(half.x * 0.78, 0.26, 0.0), 0.12, 0.05,
		Vector3.UP, Vector2(-1.0, -1.0), false
	)
	work.beam(
		Vector3(-half.x + 0.2, work.size.y - 0.46, half.z + 0.05),
		Vector3(-half.x + 0.2, work.size.y - 0.01, half.z + 0.05), 0.2, 0.07, Vector3.RIGHT,
		Vector2(-1.0, -1.0), false
	)
	work.iron(
		Vector3(-half.x + 0.2, work.size.y - 0.2, half.z - 0.1),
		Vector3(-half.x + 0.2, work.size.y - 0.2, half.z + 0.22), 0.045, 0.045, Vector3.RIGHT, false
	)


static func _bench_low(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	work.solid(
		Vector3(0.0, work.size.y * 0.5, 0.0), work.size * Vector3(0.98, 1.0, 1.0), KitWork.WOOD
	)
	work.beam(
		Vector3(-half.x, work.size.y - 0.03, 0.0), Vector3(half.x, work.size.y - 0.03, 0.0),
		work.size.z, 0.06, Vector3.BACK, Vector2(-1.0, -1.0), false
	)
	for x: float in [-0.76, 0.76]:
		work.beam(
			Vector3(x * half.x, 0.0, 0.0), Vector3(x * half.x * 0.94, work.size.y - 0.05, 0.0),
			0.05, work.size.z * 0.84, Vector3.RIGHT, Vector2(-1.0, -1.0), false
		)
