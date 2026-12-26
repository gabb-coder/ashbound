class_name KitWorksVan
extends RefCounted
## The tramway's covered van: boards on an iron-bound frame, a sliding door in
## the middle of either side, a rounded roof of tarred cloth. It runs along x
## and is too high to climb.

const MODULES: Dictionary[StringName, Vector3] = {&"tram_van": Vector3(3.8, 2.95, 1.9)}
const BOARD: float = 0.21
## Old paint, linear: dull red, dull green, a grey that was white. It is a
## factor on a warm photo under a low sun: any redder and it is the loudest thing
## in the yard.
const PAINT: Array[Color] = [
	Color(0.165, 0.112, 0.108), Color(0.112, 0.148, 0.158), Color(0.42, 0.4, 0.35),
]
## What is left where the weather has had the paint, how much of that shows on
## the worst board, and how many boards have none.
const FADED: Color = Color(0.2, 0.19, 0.185)
const MOST_FADED: float = 0.75
const BARE: float = 0.16
## Mud and rust run up from the sills: how dark a board is at its foot.
const FOOT_DARK: float = 0.5


static func build(work: KitWork, _module: StringName) -> void:
	var size: Vector3 = work.size
	var half: Vector3 = size * 0.5
	work.solid(Vector3.UP * size.y * 0.5, size, KitWork.WOOD)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.12)
	if not work.is_drawn:
		return
	KitWorksTram.running_gear(work, 0.0, 1.05)
	var paint: Color = PAINT[work.shape % PAINT.size()]
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	# What shows through the joints and where a board is out.
	by.tint = Color.WHITE * 0.02
	by.box(
		Vector3.UP * (size.y + 0.4) * 0.5, Vector3(size.x - 0.16, size.y - 0.8, size.z - 0.16),
		Basis.IDENTITY, KitMesh.Cut.SHARP
	)
	var eaves: float = size.y - 0.3
	for side: int in 4:
		var face: Transform3D = KitWorksTowers.side(size - Vector3(0.1, 0.0, 0.1), side)
		var wide: float = size.x if side % 2 == 0 else size.z
		var count: int = roundi(wide / BOARD)
		for index: int in count:
			var x: float = ((index + 0.5) / count - 0.5) * (wide - 0.06)
			if by.rng.randf() < 0.05:
				continue
			_painted(
				work, paint, face * Vector3(x, (0.56 + eaves) * 0.5, 0.0),
				Vector3(wide / count - 0.008, eaves - 0.56, 0.04), face.basis
			)
		for x: float in [-1.0, 1.0]:
			work.iron(
				face * Vector3(x * (wide * 0.5 - 0.07), 0.5, 0.035),
				face * Vector3(x * (wide * 0.5 - 0.07), eaves, 0.035), 0.09, 0.025, face.basis.x,
				false
			)
		if side % 2 == 0:
			_door(work, paint, face, eaves)
	var rows: Array[PackedVector3Array] = []
	for x: float in [-half.x - 0.04, -half.x * 0.35, half.x * 0.3, half.x + 0.04]:
		var row: PackedVector3Array = PackedVector3Array()
		for step: int in 9:
			var across: float = step / 4.0 - 1.0
			row.append(Vector3(
				x, size.y - 0.3 * across * across + by.rng.randf_range(-0.02, 0.0),
				-across * (half.z + 0.05)
			))
		rows.append(row)
	by = work.mesh(SceneryMaterials.CLOTH)
	by.tint = Color(0.075, 0.07, 0.066)
	by.burn = work.burn * 0.5
	by.skin(rows, true)
	for end: float in [-1.0, 1.0]:
		by.tint = paint * 0.8
		by.box(
			Vector3(end * (half.x - 0.05), eaves + 0.11, 0.0), Vector3(0.05, 0.26, size.z * 0.72)
		)


static func _door(work: KitWork, paint: Color, face: Transform3D, eaves: float) -> void:
	var tall: float = eaves - 0.72
	var middle: Vector3 = Vector3(work.rng.randf_range(-0.04, 0.3), 0.62 + tall * 0.5, 0.05)
	for index: int in 5:
		_painted(
			work, paint * 0.86, face * (middle + Vector3((index - 2) * 0.24, 0.0, 0.0)),
			Vector3(0.23, tall, 0.04), face.basis
		)
	var ends: Array[Vector3] = [
		Vector3(-0.56, -tall * 0.46, 0.035), Vector3(0.56, tall * 0.46, 0.035)
	]
	work.beam(
		face * (middle + ends[0]), face * (middle + ends[1]), 0.12, 0.035, face.basis.x,
		Vector2.ZERO, false
	)
	for y: float in [-tall * 0.46, tall * 0.46]:
		work.beam(
			face * (middle + Vector3(-0.6, y, 0.035)), face * (middle + Vector3(0.6, y, 0.035)),
			0.12, 0.035, face.basis.y, Vector2.ZERO, false
		)
	work.iron(
		face * Vector3(-1.3, eaves - 0.04, 0.05), face * Vector3(1.4, eaves - 0.04, 0.05), 0.06,
		0.04, face.basis.y, false
	)


## A board that still has its paint, or not: a few are bare.
static func _painted(
	work: KitWork, paint: Color, at: Vector3, measure: Vector3, turn: Basis
) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	if by.rng.randf() < BARE:
		by = work.mesh(SceneryMaterials.TIMBER)
		by.tint = Color.WHITE * by.rng.randf_range(0.7, 1.0)
		by.box(
			at, measure, turn, KitMesh.Cut.WORN, false, KitPhoto.board(by.rng, measure.x, measure.y)
		)
		return
	by.tint = paint.lerp(FADED, by.rng.randf() * MOST_FADED) * by.rng.randf_range(0.7, 1.15)
	by.burn = work.burn * by.rng.randf_range(0.0, 0.5)
	var first: int = by.corner_count()
	by.box(
		at, measure, turn, KitMesh.Cut.WORN, false, Rect2(),
		Vector2(by.burn, minf(work.burn * by.rng.randf_range(0.2, 1.1), 1.0))
	)
	by.shade(first, func(point: Vector3) -> float: return 1.0 if point.y > at.y else FOOT_DARK)
