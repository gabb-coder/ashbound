class_name KitHamletYard
extends RefCounted
## What stands outside the houses: a granary up on staddle stones, the little
## roof over the well, a porch.

const MODULES: Dictionary[StringName, Vector3] = {
	&"granary_loft": Vector3(5.4, 3.3, 3.9), &"well_house": Vector3(2.4, 3.35, 2.4),
	&"house_porch": Vector3(2.2, 2.9, 1.5), &"gable_boards": Vector3(3.9, 2.0, 0.1),
}
const RAISED: Array[StringName] = [&"gable_boards"]
const PARTS: Dictionary[StringName, int] = {&"granary_loft": 2}
## How high a granary stands off the ground, m: too low to creep under.
const STADDLE: float = 0.68
## How wide its boards are, m.
const BOARD: float = 0.36
const TARRED: Color = Color(0.30, 0.28, 0.27)
## A board on its edge, its grain along x, the upper one lapped over the lower.
const LEVEL: Basis = Basis(Vector3.RIGHT, 0.05) * Basis(Vector3.BACK, PI * 0.5)


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"granary_loft": _granary(work)
		&"well_house": _well(work)
		&"house_porch": _porch(work)
		&"gable_boards": _boards(work)


## Nine stones like mushrooms, that no rat gets over, and a box of tarred
## boards on them. Its door is in front, +z, too high to step up to.
static func _granary(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	var is_drawn: bool = work.is_drawn
	work.is_drawn = is_drawn and work.part == 0
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 0.0, 1.0]:
			var at: Vector3 = Vector3(x * (half.x - 0.35), 0.0, z * (half.z - 0.35))
			work.dressed(at + Vector3.UP * -0.2, Vector3(0.36, 1.4, 0.36))
			work.dressed(
				at + Vector3.UP * (STADDLE - 0.07), Vector3(0.66, 0.14, 0.66),
				Basis(Vector3.UP, x + z * 0.4), false, true
			)
	var high: float = work.size.y - STADDLE
	work.solid(
		Vector3(0.0, STADDLE + high * 0.5, 0.0), Vector3(work.size.x, high, work.size.z),
		KitWork.WOOD
	)
	work.plains.append(work.solids[-1])
	for side: float in [-1.0, 1.0]:
		work.plain(
			Vector3(side * (half.x - 0.35), -0.5, 0.0),
			Vector3(side * (half.x - 0.35), STADDLE, 0.0), 0.5, KitWork.STONE
		)
	work.is_drawn = is_drawn
	if not is_drawn:
		return
	var boards: int = roundi(high / BOARD)
	var tall: float = high / boards
	for side: int in 4:
		if side / 2 != work.part:
			continue
		var turn: Basis = Basis(Vector3.UP, (side * 2 + side / 2) % 4 * PI * 0.5)
		var is_long: bool = (side * 2 + side / 2) % 2 == 0
		var wide: float = work.size.x if is_long else work.size.z
		var out: float = half.z if is_long else half.x
		for board: int in boards:
			var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
			by.tint = TARRED * by.rng.randf_range(0.8, 1.5)
			var split: float = wide * by.rng.randf_range(-0.3, 0.3)
			for part: Vector2 in [
				Vector2(-wide * 0.5, split), Vector2(split, wide * 0.5)
			] as Array[Vector2]:
				if by.rng.randf() < 0.05:
					continue
				by.box(
					turn * Vector3(
						(part.x + part.y) * 0.5, STADDLE + (board + 0.5) * tall, out - 0.03
					),
					Vector3(tall * 1.02, part.y - part.x - 0.01, 0.05), turn * LEVEL,
					KitMesh.Cut.SHARP, true, KitPhoto.board(by.rng, tall, part.y - part.x)
				)
	if work.part == 1:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.tint = Color(0.06, 0.055, 0.05)
	by.box(
		Vector3(0.0, STADDLE + high * 0.5, 0.0),
		Vector3(work.size.x - 0.12, high - 0.04, work.size.z - 0.12), Basis.IDENTITY,
		KitMesh.Cut.SHARP, true
	)
	var door: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, half.z + 0.07))
	KitHamletJoinery.shut(
		work, door, Rect2(-0.5, STADDLE + 0.14, 1.0, 1.85),
		KitHamletJoinery.PAINTS[work.shape % KitHamletJoinery.PAINTS.size()], true
	)


## A ring wall, filled up to its rim long ago, and four posts with a small
## roof of slates.
static func _well(work: KitWork) -> void:
	var out: float = 0.72
	for side: int in 4:
		var turn: Basis = Basis(Vector3.UP, side * PI * 0.25)
		work.solid(
			Vector3(0.0, 0.0, 0.0), Vector3(out * 2.0 * tan(PI / 8.0), 1.7, out * 2.0),
			KitWork.STONE, turn
		)
	if work.is_drawn:
		for side: int in 8:
			var turn: Basis = Basis(Vector3.UP, side * PI * 0.25)
			for row: int in 3:
				work.stone(
					turn * Vector3(0.0, row * 0.27, out - 0.14),
					Vector3(out * 2.0 * tan(PI / 8.0) + 0.03, 0.27, 0.3), turn
				)
			work.dressed(
				turn * Vector3(0.0, 0.78, out - 0.12),
				Vector3(out * 2.0 * tan(PI / 8.0) + 0.05, 0.12, 0.36), turn, false
			)
		var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
		by.tint = work.stone_tint * 0.4
		by.box(Vector3(0.0, 0.7, 0.0), Vector3(1.0, 0.1, 1.0))
	var half: Vector3 = work.size * 0.5
	var eave: float = work.size.y - 0.8
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			work.beam(
				Vector3(x * (half.x - 0.24), -0.4, z * (half.z - 0.24)),
				Vector3(x * (half.x - 0.24), eave, z * (half.z - 0.24)), 0.15, 0.15
			)
	work.beam(
		Vector3(-half.x + 0.1, 1.95, 0.0), Vector3(half.x - 0.1, 1.95, 0.0), 0.16, 0.16,
		Vector3.BACK
	)
	for side: float in [-1.0, 1.0]:
		var turn: Basis = Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
		_small_roof(
			work, turn * Vector3(0.0, eave - 0.05, half.z + 0.08),
			turn * Vector3(0.0, work.size.y - 0.02, 0.0), work.size.x + 0.1
		)
	for x: float in [-1.0, 1.0]:
		work.beam(
			Vector3(x * (half.x - 0.24), eave - 0.08, -half.z + 0.1),
			Vector3(x * (half.x - 0.24), eave - 0.08, half.z - 0.1), 0.12, 0.14, Vector3.RIGHT
		)


## Two posts and a slope of slates before a door; the house is at -z.
static func _porch(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	for x: float in [-1.0, 1.0]:
		work.beam(
			Vector3(x * (half.x - 0.12), -0.5, half.z - 0.15),
			Vector3(x * (half.x - 0.12), work.size.y - 0.42, half.z - 0.15), 0.14, 0.14
		)
	work.beam(
		Vector3(-half.x, work.size.y - 0.4, half.z - 0.15),
		Vector3(half.x, work.size.y - 0.4, half.z - 0.15), 0.12, 0.16, Vector3.BACK
	)
	_small_roof(
		work, Vector3(0.0, work.size.y - 0.42, half.z + 0.1),
		Vector3(0.0, work.size.y + 0.12, -half.z), work.size.x + 0.2
	)


## A single plane of slates from its eave up to its ridge, `wide`.
static func _small_roof(work: KitWork, eave: Vector3, ridge: Vector3, wide: float) -> void:
	var down: Vector3 = (eave - ridge).normalized()
	var across: Vector3 = Vector3.UP.cross(down).normalized()
	var turn: Basis = Basis(across, down.cross(across), down)
	var middle: Vector3 = (eave + ridge) * 0.5 + turn.y * 0.04
	var measure: Vector3 = Vector3(wide, 0.09, eave.distance_to(ridge))
	work.solid(middle, measure, KitWork.STONE, turn)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.SLATES)
	by.ash = KitHamletRoofs.DUST
	by.tint = KitHamletRoofs.BLUE * by.rng.randf_range(0.85, 1.05)
	by.box(middle, measure, turn, KitMesh.Cut.WORN, true)


## The end of a wooden roof, board over board, each shorter than the last.
static func _boards(work: KitWork) -> void:
	var rows: int = maxi(roundi(work.size.y / 0.3), 3)
	var tall: float = work.size.y / rows
	for row: int in rows:
		var wide: float = work.size.x * (1.0 - (row + 0.7) / rows)
		var at: Vector3 = Vector3(0.0, (row + 0.5) * tall, 0.0)
		if wide < 0.2:
			continue
		work.solid(at, Vector3(wide, tall, work.size.z), KitWork.WOOD)
		if not work.is_drawn:
			continue
		var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
		by.tint = TARRED * by.rng.randf_range(0.8, 1.5)
		by.box(
			at, Vector3(tall * 1.02, wide + 0.1, 0.06), LEVEL, KitMesh.Cut.SHARP, true,
			KitPhoto.board(by.rng, tall, wide)
		)
