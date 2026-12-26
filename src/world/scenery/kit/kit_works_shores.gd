class_name KitWorksShores
extends RefCounted
## What holds something up at the works yard, or did: shores and a scaffold
## against the leaning stacks, trestles under a ramp, the mast crane that set
## stone down. What leans on something leans on it at -z.

const MODULES: Dictionary[StringName, Vector3] = {
	&"raking_shore": Vector3(3.4, 9.0, 5.0), &"works_scaffold": Vector3(3.9, 9.7, 1.5),
	&"ramp_trestle": Vector3(3.5, 2.2, 0.5), &"mast_crane": Vector3(9.0, 12.0, 2.4),
}
## From one deck of a scaffold to the next, and how high the stone lies under
## the first: from there nobody gets up onto it, m.
## Drawn only: nothing solid may be added to the course, where the ramp is.
const NOT_SOLID: Array[StringName] = [&"ramp_trestle"]
const LIFT: float = 3.05
const STOCK: float = 1.11
const BAULK: float = 0.3


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"raking_shore": _shore(work)
		&"works_scaffold": _scaffold(work)
		&"ramp_trestle": _ramp(work)
		&"mast_crane": _crane(work)


## On both sides of the middle a baulk from a sole plate up to a wall, too steep
## to walk up, and two struts from it to the same wall.
static func _shore(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	for side: float in [-1.0, 1.0]:
		var x: float = side * (half.x - BAULK * 0.5)
		var foot: Vector3 = Vector3(x, -0.12, half.z - 0.3)
		var head: Vector3 = Vector3(x, work.size.y, -half.z)
		var burnt: float = work.burn * (0.9 if side > 0.0 else 0.5)
		work.beam(foot, head, BAULK, BAULK, Vector3.RIGHT, Vector2(work.burn * 0.2, burnt))
		for share: float in [0.3, 0.55]:
			var from: Vector3 = foot.lerp(head, share)
			work.beam(
				from, Vector3(x, from.y + 0.35, -half.z), BAULK * 0.7, BAULK * 0.7, Vector3.RIGHT,
				Vector2(work.burn * 0.3, burnt)
			)
		work.beam(
			Vector3(x, 0.06, half.z), Vector3(x, 0.06, half.z - 1.7), 0.42, 0.14, Vector3.RIGHT,
			Vector2.ZERO, false
		)
	for share: float in [0.33, 0.62]:
		var at: Vector3 = Vector3(0.0, work.size.y * share, lerpf(half.z - 0.3, -half.z, share))
		work.beam(
			at - Vector3.RIGHT * half.x, at + Vector3.RIGHT * half.x, 0.12, 0.24, Vector3.UP
		)
	work.beam(
		Vector3(-half.x, work.size.y * 0.33, lerpf(half.z - 0.3, -half.z, 0.33) + 0.1),
		Vector3(half.x, work.size.y * 0.62, lerpf(half.z - 0.3, -half.z, 0.62) + 0.1), 0.08, 0.18,
		Vector3.UP, Vector2(-1.0, -1.0), false
	)


## Two pairs of poles, three lifts of boards, half of the top one burnt. Slabs
## that were to go up next are stacked at its foot, between the poles.
static func _scaffold(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	var stock: Vector3 = Vector3(work.size.x, STOCK, work.size.z)
	work.solid(Vector3.UP * STOCK * 0.5, stock, KitWork.STONE)
	if work.is_drawn:
		var by: KitMesh = work.mesh(KitWorksStone.STONE)
		for slab: int in 8:
			KitWorksStone.colour(work, by, 0.75)
			KitWorksStone.block(by, Transform3D(
				Basis(Vector3.UP, by.rng.randf_range(-0.02, 0.02)), Vector3(
					(slab % 2 - 0.5) * stock.x * 0.49, (floori(slab * 0.5) + 0.5) * STOCK * 0.25, 0.0
				)
			), Vector3(stock.x * 0.48, STOCK * 0.25 - 0.03, stock.z - by.rng.randf_range(0.0, 0.1)))
	for row: float in [-1.0, 1.0]:
		for index: int in 2:
			var x: float = (index * 2 - 1) * (half.x - 0.15)
			var high: float = work.size.y - work.rng.randf_range(0.0, 0.3 + index)
			work.pole(
				Vector3(x, STOCK + 0.1, row * (half.z - 0.1)),
				Vector3(x + 0.06, high, row * (half.z - 0.12)),
				0.085, 0.06, Vector2(work.burn * 0.2, work.burn * (0.4 + index * 0.8))
			)
	var lifts: int = floori(work.size.y / LIFT)
	for lift: int in lifts:
		var y: float = LIFT * (lift + 1) - 0.04
		for row: float in [-1.0, 1.0]:
			work.pole(
				Vector3(-half.x - 0.12, y, row * (half.z - 0.2)),
				Vector3(half.x + 0.12, y - 0.05, row * (half.z - 0.2)), 0.06, 0.05,
				Vector2(-1.0, -1.0)
			)
		var to: float = half.x - (0.0 if lift < lifts - 1 else half.x * 0.9)
		var boards: Vector3 = Vector3(to + half.x, 0.06, work.size.z - 0.36)
		work.solid(Vector3((to - half.x) * 0.5, y + 0.09, 0.0), boards, KitWork.WOOD)
		for board: int in 5:
			var z: float = ((board + 0.5) / 5.0 - 0.5) * boards.z
			var short: float = work.rng.randf_range(0.0, 0.08)
			work.beam(
				Vector3(-half.x + short, y + 0.09, z), Vector3(to - short, y + 0.09, z),
				boards.z / 5.0 - 0.012, 0.05, Vector3.BACK,
				Vector2(work.burn * 0.2, work.burn * (0.4 if lift < lifts - 1 else 1.6)), false
			)
	for lift: int in lifts:
		var way: float = 1.0 if lift % 2 == 0 else -1.0
		var from: float = LIFT * lift + (0.15 if lift > 0 else STOCK + 0.12)
		work.pole(
			Vector3(-way * (half.x - 0.3), from, half.z - 0.02),
			Vector3(way * (half.x - 0.3), LIFT * (lift + 1), half.z - 0.02), 0.05, 0.045,
			Vector2(-1.0, -1.0)
		)


## Two posts and a head under the high end of a ramp, braced: drawn only, for
## nothing solid may be added to the course.
static func _ramp(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	for x: float in [-half.x + 0.12, half.x - 0.12]:
		work.beam(
			Vector3(x, -0.2, 0.0), Vector3(x, work.size.y - 0.2, 0.0), 0.2, 0.2, Vector3.RIGHT,
			Vector2.ZERO, false
		)
	work.beam(
		Vector3(-half.x, work.size.y - 0.11, 0.0), Vector3(half.x, work.size.y - 0.11, 0.0), 0.22, 0.22,
		Vector3.BACK, Vector2.ZERO, false
	)
	for way: float in [-1.0, 1.0]:
		work.beam(
			Vector3(-way * (half.x - 0.2), 0.25, way * 0.1),
			Vector3(way * (half.x - 0.2), work.size.y - 0.3, way * 0.1), 0.06, 0.16, Vector3.BACK,
			Vector2.ZERO, false
		)


## A mast on a block of stone and a boom from it toward +x, held up by chains;
## a slab hangs from its end as it did when the work stopped.
static func _crane(work: KitWork) -> void:
	var size: Vector3 = work.size
	var foot: float = -size.x * 0.5 + size.z * 0.5
	var high: float = size.y
	work.solid(Vector3(foot, 0.25, 0.0), Vector3(size.z, 1.3, size.z), KitWork.STONE)
	if work.is_drawn:
		var by: KitMesh = work.mesh(KitWorksStone.STONE)
		for part: int in 4:
			KitWorksStone.colour(work, by, 0.7)
			KitWorksStone.block(by, Transform3D(Basis.IDENTITY, Vector3(
				foot + (part % 2 - 0.5) * size.z * 0.5, 0.35, (part / 2 - 0.5) * size.z * 0.5
			)), Vector3(size.z * 0.5 - 0.02, 1.1, size.z * 0.5 - 0.02))
	work.pole(
		Vector3(foot, 0.85, 0.0), Vector3(foot, high, 0.0), 0.26, 0.18,
		Vector2(work.burn * 0.2, work.burn * 0.7), true, SceneryMaterials.TIMBER, 8
	)
	var heel: Vector3 = Vector3(foot + 0.3, 3.0, 0.0)
	var end: Vector3 = Vector3(size.x * 0.5 - 0.5, high * 0.8, 0.0)
	work.beam(heel, end, 0.24, 0.3, Vector3.BACK, Vector2(work.burn * 0.3, work.burn * 0.3))
	for y: float in [1.6, 3.0, high - 0.5]:
		work.pole(
			Vector3(foot, y, 0.0), Vector3(foot, y + 0.16, 0.0), 0.29, 0.29, Vector2.ZERO, false,
			SceneryMaterials.IRON, 8
		)
	for side: float in [-0.12, 0.12]:
		work.iron(
			Vector3(foot, high - 0.4, side), end + Vector3(0.0, 0.1, side), 0.05, 0.05, Vector3.BACK
		)
	for side: float in [-1.0, 1.0]:
		work.iron(
			Vector3(foot + 0.05, 1.5, side * 0.26), Vector3(foot + 0.05, 1.5, side * 0.62), 0.5, 0.5,
			Vector3.RIGHT, false
		)
	var hook: Vector3 = Vector3(end.x, 4.5, 0.0)
	work.iron(end, hook + Vector3.UP * 0.2, 0.05, 0.05, Vector3.RIGHT)
	work.iron(hook, hook + Vector3.UP * 0.32, 0.14, 0.09, Vector3.RIGHT, false)
	work.solid(
		Vector3(end.x, 3.55, 0.0), Vector3(1.0, 0.5, 1.7), KitWork.STONE, Basis(Vector3.UP, 0.3)
	)
	if work.is_drawn:
		var by: KitMesh = work.mesh(KitWork.DRESSED)
		by.tint = KitWorksTram.FRESH * 0.85
		by.burn = 0.0
		KitWorksStone.block(by, Transform3D(
			Basis(Vector3.UP, 0.3), Vector3(end.x, 3.55, 0.0)
		), Vector3(1.0, 0.5, 1.7))
	for side: float in [-1.0, 1.0]:
		var corner: Vector3 = Vector3(end.x, 3.8, 0.0) + Basis(Vector3.UP, 0.3) * Vector3(
			0.0, 0.0, side * 0.7
		)
		work.iron(corner, hook, 0.035, 0.035, Vector3.RIGHT)
