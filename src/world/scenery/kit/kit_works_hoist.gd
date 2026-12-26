class_name KitWorksHoist
extends RefCounted
## The works yard's hoist: a post with an arm held up by a strut, the rope over
## two sheaves, a winch with its handwheel at the foot. What it was lifting when
## the work stopped still hangs under the arm, a sawn block or a tray of setts:
## from afar that load is what tells anyone what the post is for.

const MODULES: Dictionary[StringName, Vector3] = {&"hoist_post": Vector3(3.4, 8.0, 0.9)}
const POST: float = 0.28
## The arm lies so far under the top of the post, m.
const ARM_UNDER: float = 0.9
## The winch: how large its box is. Low enough to get up on.
const WINCH: Vector3 = Vector3(0.7, 1.19, 0.66)
## Where the post is solid from, m: just over the winch, and out of an animal's
## way, which the baking of its ground counts.
const POST_FROM: float = 1.21
const WHEEL: float = 0.38
const SPOKES: int = 6
## The load: how large it is, how far its underside is over the ground and how
## far its hook over its top, m.
const LOAD: Vector3 = Vector3(1.1, 0.46, 0.66)
const HANGS: float = 4.1
const SLING: float = 0.8
const ROPE: float = 0.035


static func build(work: KitWork, _module: StringName) -> void:
	var size: Vector3 = work.size
	var foot: float = -size.x * 0.5 + size.z * 0.5
	_footing(work, foot)
	var high: float = size.y
	var charred: Vector2 = Vector2(work.burn * 0.2, work.burn * 0.8)
	work.solid(Vector3(foot, WINCH.y * 0.5, 0.0), WINCH, KitWork.WOOD)
	work.solid(
		Vector3(foot, (high + POST_FROM) * 0.5, 0.0), Vector3(POST, high - POST_FROM, POST),
		KitWork.WOOD
	)
	work.beam(
		Vector3(foot, 0.1, 0.0), Vector3(foot, high, 0.0), POST, POST, Vector3.RIGHT, charred, false
	)
	var arm: float = high - ARM_UNDER
	var end: Vector3 = Vector3(size.x * 0.5, arm + 0.1, 0.0)
	work.beam(Vector3(foot - 0.3, arm, 0.0), end, 0.2, 0.24, Vector3.BACK, charred)
	work.beam(
		Vector3(foot, arm - 1.7, 0.0), Vector3(foot + 1.6, arm, 0.0), 0.16, 0.18, Vector3.BACK, charred
	)
	work.iron(Vector3(foot, high - 0.1, 0.0), end + Vector3.UP * 0.1, 0.035, 0.035, Vector3.BACK)
	for y: float in [1.9, high - 0.4]:
		work.iron(
			Vector3(foot, y, 0.0), Vector3(foot, y + 0.12, 0.0), 0.31, 0.31, Vector3.RIGHT, false
		)
	var over: Vector3 = end - Vector3(0.3, 0.06, 0.0)
	_rope(work, foot, over)
	_load(work, over.x)
	_winch(work, foot)


static func _footing(work: KitWork, foot: float) -> void:
	var wide: float = work.size.z
	work.reach(Vector3(foot, 0.1, 0.0), Vector3(wide, 0.3, wide))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	for part: int in 4:
		KitWorksStone.colour(work, by, 0.7)
		KitWorksStone.block(by, Transform3D(Basis.IDENTITY, Vector3(
			foot + (part % 2 - 0.5) * wide * 0.5, 0.05, (part / 2 - 0.5) * wide * 0.5
		)), Vector3(wide * 0.5 - 0.02, 0.4, wide * 0.5 - 0.02))


## Up from the winch, over a sheave on the post, along the arm, over another
## and down to the load, whose hook it carries.
static func _rope(work: KitWork, foot: float, over: Vector3) -> void:
	var side: float = POST * 0.5 + 0.05
	var top: Vector3 = Vector3(foot + side, over.y - 0.26, 0.0)
	work.beam(
		Vector3(foot + side, 1.0, 0.0), top, ROPE, ROPE, Vector3.BACK, Vector2.ZERO, false
	)
	work.beam(top, over - Vector3(0.1, 0.12, 0.0), ROPE, ROPE, Vector3.BACK, Vector2.ZERO, false)
	work.beam(
		over, Vector3(over.x, HANGS + LOAD.y, 0.0), ROPE, ROPE, Vector3.BACK, Vector2.ZERO
	)
	for at: Vector3 in [top, over - Vector3(0.0, 0.14, 0.0)]:
		work.pole(
			at - Vector3(0.0, 0.0, 0.05), at + Vector3(0.0, 0.0, 0.05), 0.12, 0.12, Vector2.ZERO,
			false, SceneryMaterials.IRON, 8
		)


## What hangs there, and the slings it hangs in.
static func _load(work: KitWork, x: float) -> void:
	var turn: Basis = Basis(Vector3.UP, 0.35 + work.shape * 0.4)
	var middle: Vector3 = Vector3(x, HANGS + LOAD.y * 0.5, 0.0)
	work.solid(middle, LOAD, KitWork.STONE, turn)
	var is_tray: bool = work.shape % 2 == 1
	if work.is_drawn:
		if is_tray:
			_tray(work, middle, turn)
		else:
			var by: KitMesh = work.mesh(KitWork.DRESSED)
			by.tint = KitWorksTram.FRESH * 0.9
			by.burn = 0.0
			KitWorksStone.block(by, Transform3D(turn, middle), LOAD)
	var hook: Vector3 = Vector3(x, HANGS + LOAD.y + SLING, 0.0)
	work.iron(hook, hook + Vector3.UP * 0.32, 0.14, 0.09, Vector3.RIGHT, false)
	for along: float in [-0.33, 0.33]:
		var edges: Array[Vector3] = []
		for across: float in [-0.52, 0.52]:
			var low: Vector3 = middle + turn * (Vector3(along, -0.52, across) * LOAD)
			var high: Vector3 = middle + turn * (Vector3(along, 0.52, across) * LOAD)
			work.beam(low, high, 0.05, 0.02, turn.x, Vector2.ZERO, false)
			work.beam(high, hook, 0.032, 0.032, turn.x, Vector2.ZERO, false)
			edges.append(low)
		work.beam(edges[0], edges[1], 0.05, 0.02, turn.x, Vector2.ZERO, false)


## A tray of boards with setts in it.
static func _tray(work: KitWork, middle: Vector3, turn: Basis) -> void:
	var wood: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	var low: float = LOAD.y * 0.5
	wood.tint = Color.WHITE * 0.7
	wood.box(
		middle - Vector3.UP * (low - 0.03), Vector3(LOAD.x, 0.06, LOAD.z), turn,
		KitMesh.Cut.WORN, true
	)
	for side: float in [-1.0, 1.0]:
		wood.tint = Color.WHITE * wood.rng.randf_range(0.6, 0.9)
		wood.box(
			middle + turn * Vector3(0.0, 0.12 - low, side * (LOAD.z * 0.5 - 0.015)),
			Vector3(LOAD.x, 0.2, 0.03), turn, KitMesh.Cut.WORN, true
		)
		wood.box(
			middle + turn * Vector3(side * (LOAD.x * 0.5 - 0.015), 0.12 - low, 0.0),
			Vector3(0.03, 0.2, LOAD.z - 0.06), turn, KitMesh.Cut.WORN, true
		)
	var by: KitMesh = work.mesh(KitWork.DRESSED)
	for index: int in 8:
		by.tint = KitWorksTram.FRESH * by.rng.randf_range(0.6, 0.9)
		by.burn = 0.0
		by.box(
			middle + turn * Vector3(
				(index % 4 - 1.5) * 0.25, 0.25 - low + by.rng.randf_range(-0.04, 0.02),
				(index / 4 - 0.5) * 0.3
			),
			Vector3(0.23, 0.36, 0.27), turn * Basis(Vector3.UP, by.rng.randf_range(-0.1, 0.1)),
			KitMesh.Cut.WORN
		)


## Two cheeks of plank on either side of the post, a drum before it and a wheel
## to turn it by.
static func _winch(work: KitWork, foot: float) -> void:
	for side: float in [-1.0, 1.0]:
		var z: float = side * (WINCH.z * 0.5 - 0.09)
		for lean: float in [-1.0, 1.0]:
			work.beam(
				Vector3(foot + lean * 0.33, 0.12, z), Vector3(foot + lean * 0.12, WINCH.y, z), 0.13,
				0.07, Vector3.RIGHT, Vector2.ZERO, false
			)
		for y: float in [0.38, 0.88]:
			work.beam(
				Vector3(foot - 0.3, y, z), Vector3(foot + 0.3, y, z), 0.16, 0.06, Vector3.UP,
				Vector2.ZERO, false
			)
	var axle: Vector3 = Vector3(foot + POST * 0.5 + 0.12, 0.88, 0.0)
	work.pole(
		axle - Vector3(0.0, 0.0, 0.22), axle + Vector3(0.0, 0.0, 0.22), 0.12, 0.12, Vector2.ZERO,
		false, SceneryMaterials.TIMBER, 8
	)
	if not work.is_drawn:
		return
	var hub: Vector3 = Vector3(foot, 0.86, WINCH.z * 0.5 + 0.02)
	var by: KitMesh = work.mesh(SceneryMaterials.IRON)
	by.tint = Color.WHITE * 0.8
	var path: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	for corner: int in 15:
		var angle: float = TAU * corner / 14.0
		path.append(hub + Vector3(cos(angle), sin(angle), 0.0) * WHEEL)
		radii.append(0.024)
	by.tube(path, radii, 5)
	for spoke: int in SPOKES:
		var way: Vector3 = Vector3(
			cos(TAU * spoke / SPOKES + 0.2), sin(TAU * spoke / SPOKES + 0.2), 0.0
		)
		by.box(
			hub + way * WHEEL * 0.5, Vector3(WHEEL, 0.03, 0.025),
			Basis(way, Vector3.BACK.cross(way), Vector3.BACK), KitMesh.Cut.SHARP, true
		)
	work.pole(
		hub + Vector3(0.0, 0.0, -0.1), hub + Vector3(0.0, 0.0, 0.05), 0.055, 0.055, Vector2.ZERO,
		false, SceneryMaterials.IRON, 6
	)
