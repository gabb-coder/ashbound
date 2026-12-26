class_name KitJoinery
extends RefCounted
## What a joiner made: door leaves, window frames, ladders.

const MODULES: Dictionary[StringName, Vector3] = {
	&"door": Vector3(1.1, 2.1, 0.08), &"door_down": Vector3(1.1, 0.1, 2.1),
	&"window": Vector3(1.4, 1.4, 0.12), &"ladder": Vector3(0.5, 3.4, 0.08),
	&"ladder_down": Vector3(3.4, 0.09, 0.5),
}
const RAISED: Array[StringName] = [&"window"]


static func build(work: KitWork, module: StringName) -> void:
	work.fittings = SceneryMaterials.TIMBER
	var half: Vector3 = work.size * 0.5
	match module:
		&"door": _leaf(work, Transform3D.IDENTITY, false)
		&"door_down": _leaf(
			work, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.05, -half.z)), true
		)
		&"window": _window(work)
		&"ladder": _ladder(work, Transform3D.IDENTITY, work.size.y, work.size.x)
		&"ladder_down":
			_ladder(
				work,
				Transform3D(
					Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, PI * 0.5),
					Vector3(half.x, 0.06, 0.0)
				),
				work.size.x, work.size.z
			)


## A boarded leaf, hinged at its -x edge: boards, two ledges and a brace. In
## `frame` its foot is at y 0 and it stands up.
static func _leaf(work: KitWork, frame: Transform3D, is_down: bool) -> void:
	var wide: float = work.size.x
	var high: float = work.size.z if is_down else work.size.y
	work.solid(
		frame * Vector3(0.0, high * 0.5, 0.0), Vector3(wide, high, 0.07), KitWork.WOOD, frame.basis
	)
	work.reach(frame * Vector3(0.0, high * 0.5, 0.0), Vector3(wide + 0.1, high, 0.18), frame.basis)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	var boards: int = maxi(roundi(wide / 0.18), 3)
	for board: int in boards:
		var x: float = ((board + 0.5) / boards - 0.5) * wide
		var short: float = by.rng.randf_range(0.0, 0.03) + (
			by.rng.randf_range(0.1, 0.7) if work.burn > 0.4 and by.rng.randf() < 0.3 else 0.0
		)
		work.beam(
			frame * Vector3(x, 0.02, 0.0), frame * Vector3(x, high - short, 0.0),
			wide / boards - 0.012, 0.03, frame.basis.x,
			Vector2(work.burn * 0.6, 1.0 if short > 0.1 else work.burn), false
		)
	for y: float in [0.2, 0.78]:
		work.beam(
			frame * Vector3(-wide * 0.5, high * y, 0.032),
			frame * Vector3(wide * 0.5, high * y, 0.032), 0.16, 0.035, frame.basis.y,
			Vector2(-1.0, -1.0), false
		)
		work.iron(
			frame * Vector3(-wide * 0.5 - 0.02, high * y, -0.024),
			frame * Vector3(wide * 0.28, high * y, -0.024), 0.05, 0.012, frame.basis.y, false
		)
	work.beam(
		frame * Vector3(-wide * 0.44, high * 0.24, 0.032),
		frame * Vector3(wide * 0.44, high * 0.74, 0.032), 0.12, 0.03, frame.basis.x,
		Vector2(-1.0, -1.0), false
	)


## What is left in a window: the frame, a mullion, a transom, a cracked pane
## or none.
static func _window(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	var singe: Vector2 = Vector2(work.burn * 0.7, work.burn)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(side * (half.x - 0.04), 0.0, 0.0),
			Vector3(side * (half.x - 0.04), work.size.y, 0.0), 0.08, work.size.z, Vector3.RIGHT,
			singe
		)
	work.beam(
		Vector3(-half.x, 0.04, 0.0), Vector3(half.x, 0.04, 0.0), 0.08, work.size.z, Vector3.UP,
		singe
	)
	work.beam(
		Vector3(-half.x, work.size.y - 0.04, 0.0), Vector3(half.x, work.size.y - 0.04, 0.0), 0.08,
		work.size.z, Vector3.UP, singe
	)
	var mullions: int = maxi(roundi(work.size.x / 0.7) - 1, 1)
	for index: int in mullions:
		var x: float = ((index + 1.0) / (mullions + 1) - 0.5) * work.size.x
		var top: float = work.size.y if work.rng.randf() > 0.3 else work.size.y * 0.55
		work.beam(
			Vector3(x, 0.0, 0.0), Vector3(x, top, 0.0), 0.06, 0.07, Vector3.RIGHT,
			Vector2(singe.x, singe.y if top == work.size.y else 1.0)
		)
	if work.rng.randf() < 0.7:
		work.beam(
			Vector3(-half.x, work.size.y * 0.58, 0.0),
			Vector3(half.x * 0.1, work.size.y * 0.58, 0.0), 0.05, 0.05, Vector3.UP,
			Vector2(singe.x, 0.9)
		)


## Two stiles and the rungs between them; a few are gone.
static func _ladder(work: KitWork, frame: Transform3D, high: float, wide: float) -> void:
	for side: float in [-1.0, 1.0]:
		work.pole(
			frame * Vector3(side * wide * 0.5, 0.0, 0.0),
			frame * Vector3(side * wide * 0.44, high, 0.0), 0.04, 0.032, Vector2(-1.0, -1.0), true,
			SceneryMaterials.TIMBER, 5
		)
	var rungs: int = floori(high / 0.3)
	for rung: int in rungs:
		if work.rng.randf() < 0.14:
			continue
		var y: float = (rung + 0.6) * high / rungs
		work.beam(
			frame * Vector3(-wide * 0.48, y, 0.0), frame * Vector3(wide * 0.48, y, 0.0), 0.035,
			0.035, Vector3.UP, Vector2(-1.0, -1.0), true
		)
