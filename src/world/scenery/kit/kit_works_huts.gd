class_name KitWorksHuts
extends RefCounted
## The works yard's small tarred sheds, shut up and slated, their doors in the
## paint of the tramway's vans; and a ladder against something.

const MODULES: Dictionary[StringName, Vector3] = {
	&"tarred_shed": Vector3(4.4, 3.8, 3.2), &"ladder_up": Vector3(0.6, 6.0, 1.6),
}
const TAR: Vector2 = Vector2(0.24, 0.46)
const SLATE: Color = Color(0.5, 0.57, 0.68)
const PLANK: float = 0.23
## The roof falls this much from its front to its back, and stands out so far, m.
const PITCH: float = 0.7
const EAVES: float = 0.14
const LEAF: Vector2 = Vector2(1.15, 2.05)


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"tarred_shed": _shed(work)
		&"ladder_up": _lean(work)


static func _shed(work: KitWork) -> void:
	var size: Vector3 = work.size
	var half: Vector3 = Vector3(size.x * 0.5 - EAVES, 0.0, size.z * 0.5 - EAVES)
	var front: float = size.y - 0.18
	var back: float = front - PITCH
	work.solid(
		Vector3.UP * back * 0.5, Vector3(half.x * 2.0, back, half.z * 2.0), KitWork.WOOD
	)
	var foot: Vector3 = Vector3(0.0, back, -half.z)
	var up: Vector3 = (Vector3(0.0, front, half.z) - foot).normalized()
	var turn: Basis = Basis(Vector3.RIGHT, up.cross(Vector3.RIGHT), up)
	var long: float = half.z * 2.0 / up.z
	# What is under the slope, and the slates over it.
	var deep: float = PITCH * up.z
	work.solid(
		foot + up * long * 0.5 - turn.y * deep * 0.5 + Vector3.FORWARD * 0.02,
		Vector3(half.x * 2.0, deep, long - 0.1), KitWork.WOOD, turn
	)
	var slates: Vector3 = Vector3(size.x, 0.09, long + EAVES * 2.0)
	work.solid(foot + up * long * 0.5 + turn.y * 0.06, slates, KitWork.STONE, turn)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3.ONE * 0.12)
	if not work.is_drawn:
		return
	_walls(work, half, back, front)
	_roof(work, Transform3D(turn, foot + up * long * 0.5 + turn.y * 0.06), slates)
	_door(work, half)
	var side: float = 1.0 if work.shape % 2 == 0 else -1.0
	ladder(
		work, Transform3D(
			Basis(Vector3.UP, side * PI * 0.5) * Basis(Vector3.BACK, -PI * 0.5),
			Vector3(side * (half.x + 0.06), 1.62, 0.0)
		), half.z * 1.86, 0.42, true
	)


## Upright boards, black with tar, a batten over every joint in front.
static func _walls(work: KitWork, half: Vector3, back: float, front: float) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	for index: int in 4:
		var face: Transform3D = KitWorksTowers.side(half * 2.0, index)
		var wide: float = half.x if index % 2 == 0 else half.z
		var count: int = roundi(wide * 2.0 / PLANK)
		for board: int in count:
			var x: float = ((board + 0.5) / count * 2.0 - 1.0) * wide
			var at: Vector3 = face * Vector3(x, 0.0, 0.0)
			var high: float = lerpf(back, front, (at.z / half.z + 1.0) * 0.5) - 0.03
			by.tint = Color.WHITE * by.rng.randf_range(TAR.x, TAR.y)
			if by.rng.randf() < 0.1:
				by.tint = Color.WHITE * by.rng.randf_range(0.7, 1.0)
			by.box(
				at + Vector3.UP * (high * 0.5 - 0.05), Vector3(
					wide * 2.0 / count - 0.012, high, 0.05
				), face.basis, KitMesh.Cut.WORN, false, KitPhoto.board(by.rng, PLANK, high),
				Vector2(work.burn * 0.2, work.burn * by.rng.randf_range(0.2, 0.9))
			)


static func _roof(work: KitWork, plane: Transform3D, measure: Vector3) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.SLATES)
	by.tint = SLATE
	by.ash = work.ash * 0.45
	by.burn = 0.0
	# Its photo has the slates' courses running across it.
	var bays: int = 3
	for bay: int in bays:
		by.tint = SLATE * by.rng.randf_range(0.82, 1.08)
		var x: float = ((bay + 0.5) / bays - 0.5) * measure.x
		by.box(
			plane * Vector3(x, by.rng.randf_range(-0.012, 0.008), by.rng.randf_range(-0.03, 0.03)),
			Vector3(measure.x / bays, measure.y, measure.z), plane.basis, KitMesh.Cut.SHARP, true
		)
	for hole: int in 5:
		by.tint = Color.WHITE * 0.05
		by.box(
			plane * Vector3(
				by.rng.randf_range(-0.42, 0.42) * measure.x, measure.y * 0.5 - 0.004,
				by.rng.randf_range(-0.4, 0.4) * measure.z
			),
			Vector3(by.rng.randf_range(0.22, 0.6), 0.02, 0.24), plane.basis
		)
	for end: float in [-1.0, 1.0]:
		work.beam(
			plane * Vector3(end * (measure.x * 0.5 - 0.02), -0.05, -measure.z * 0.5),
			plane * Vector3(end * (measure.x * 0.5 - 0.02), -0.05, measure.z * 0.5),
			0.04, 0.12, Vector3.RIGHT, Vector2.ZERO, false
		)


## A ledged door, shut, and a shuttered window beside it.
static func _door(work: KitWork, half: Vector3) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	var paint: Color = KitWorksVan.PAINT[work.shape % KitWorksVan.PAINT.size()]
	var at: Vector3 = Vector3(-half.x * 0.36, LEAF.y * 0.5 + 0.04, half.z + 0.045)
	for board: int in 5:
		by.tint = paint * by.rng.randf_range(0.62, 1.05)
		by.burn = work.burn * by.rng.randf_range(0.0, 0.4)
		by.box(
			at + Vector3.RIGHT * ((board + 0.5) / 5.0 - 0.5) * LEAF.x,
			Vector3(LEAF.x / 5.0 - 0.01, LEAF.y, 0.04), Basis.IDENTITY, KitMesh.Cut.WORN
		)
	by.burn = 0.0
	for y: float in [-0.36, 0.36]:
		by.tint = paint * 0.8
		by.box(at + Vector3(0.0, y * LEAF.y, 0.03), Vector3(LEAF.x, 0.14, 0.03))
	by.box(
		at + Vector3(0.0, 0.0, 0.03), Vector3(0.12, LEAF.y * 0.84, 0.025), Basis(Vector3.BACK, 0.62)
	)
	var window: Vector3 = Vector3(half.x * 0.5, 1.55, half.z + 0.045)
	for leaf: float in [-1.0, 1.0]:
		by.tint = paint * by.rng.randf_range(0.7, 0.9)
		by.box(
			window + Vector3.RIGHT * leaf * 0.24, Vector3(0.46, 0.8, 0.04), Basis.IDENTITY,
			KitMesh.Cut.WORN
		)
	for x: float in [-1.0, 1.0]:
		work.beam(
			at + Vector3(x * (LEAF.x * 0.5 + 0.06), -LEAF.y * 0.5, 0.0),
			at + Vector3(x * (LEAF.x * 0.5 + 0.06), LEAF.y * 0.5 + 0.08, 0.0), 0.11, 0.07,
			Vector3.RIGHT, Vector2.ZERO, false
		)
		work.beam(
			window + Vector3(-0.54, x * 0.45, 0.0), window + Vector3(0.54, x * 0.45, 0.0), 0.09, 0.07,
			Vector3.UP, Vector2.ZERO, false
		)
	work.beam(
		at + Vector3(-LEAF.x * 0.5 - 0.14, LEAF.y * 0.5 + 0.1, 0.0),
		at + Vector3(LEAF.x * 0.5 + 0.14, LEAF.y * 0.5 + 0.1, 0.0), 0.13, 0.08, Vector3.UP,
		Vector2.ZERO, false
	)


## It leans on something at -z, too steep to be walked up.
static func _lean(work: KitWork) -> void:
	var size: Vector3 = work.size
	var foot: Vector3 = Vector3(0.0, 0.0, size.z * 0.5 - 0.1)
	var way: Vector3 = Vector3(0.0, size.y, 0.1 - size.z)
	var up: Vector3 = way.normalized()
	ladder(
		work, Transform3D(Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up)), foot + way * 0.5),
		way.length(), size.x, false
	)


## A ladder along the y of `frame`, its middle there, `flat`: drawn only.
static func ladder(
	work: KitWork, frame: Transform3D, long: float, wide: float, flat: bool
) -> void:
	if flat:
		work.reach(frame.origin, Vector3(wide, long, 0.08), frame.basis)
	else:
		work.solid(frame.origin, Vector3(wide, long, 0.08), KitWork.WOOD, frame.basis)
	for side: float in [-1.0, 1.0]:
		var x: float = side * (wide * 0.5 - 0.035)
		work.beam(
			frame * Vector3(x, -long * 0.5, 0.0), frame * Vector3(x, long * 0.5, 0.0), 0.06, 0.075,
			frame.basis.x, Vector2(work.burn * 0.1, work.burn * 0.6), false
		)
	var rungs: int = roundi(long / 0.3)
	for rung: int in rungs:
		if work.rng.randf() < 0.07:
			continue
		var y: float = ((rung + 0.5) / rungs - 0.5) * long
		work.beam(
			frame * Vector3(-wide * 0.5 + 0.04, y, 0.0), frame * Vector3(wide * 0.5 - 0.04, y, 0.0),
			0.035, 0.04, frame.basis.y, Vector2.ZERO, false
		)
