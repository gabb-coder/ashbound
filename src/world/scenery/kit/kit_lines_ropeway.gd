class_name KitLinesRopeway
extends RefCounted
## What a ropeway has besides its towers (KitLinesTowers): the frame with the
## great wheels at the end of a line, and the trays the stone travelled in. The
## line runs along x.

const MODULES: Dictionary[StringName, Vector3] = {
	&"line_station": Vector3(9.0, 7.0, 5.0),
	&"line_tray": Vector3(1.7, 2.7, 1.1), &"line_tray_down": Vector3(1.7, 0.9, 1.1),
}
const RAISED: Array[StringName] = [&"line_tray"]
const WHEEL_SIDES: int = 10


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"line_station": _station(work, Vector2(work.size.x, work.size.z) * 0.5)
		&"line_tray": _tray(work)
		&"line_tray_down": _tray_down(work)


## The end of a line, or where its ropes are kept taut: a frame of six posts
## with the great wheels lying in it and a roof of which little is left.
static func _station(work: KitWork, half: Vector2) -> void:
	var high: float = work.size.y
	for x: float in [-1.0, 0.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			var foot: Vector3 = Vector3(x * half.x * 0.92, 0.0, side * half.y * 0.9)
			work.beam(foot - Vector3.UP * 0.25, foot + Vector3.UP * (high - 0.2), 0.32, 0.32)
			work.dressed(foot + Vector3.UP * 0.1, Vector3(0.8, 0.86, 0.8))
			work.beam(
				foot + Vector3(0.0, high - 0.4, 0.0), Vector3(foot.x, high + 1.5, 0.0), 0.16, 0.18,
				Vector3.RIGHT
			)
			if x < 1.0:
				work.beam(
					foot + Vector3(0.0, high - 1.9, 0.0),
					foot + Vector3(half.x * 0.46, high - 0.4, 0.0), 0.16, 0.16, Vector3.BACK
				)
		work.beam(
			Vector3(x * half.x * 0.92, high - 0.4, -half.y * 0.96),
			Vector3(x * half.x * 0.92, high - 0.4, half.y * 0.96), 0.3, 0.34, Vector3.RIGHT
		)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(-half.x, high - 0.1, side * half.y * 0.9),
			Vector3(half.x, high - 0.1, side * half.y * 0.9), 0.26, 0.28, Vector3.BACK
		)
	work.beam(Vector3(-half.x, high + 1.5, 0.0), Vector3(half.x, high + 1.5, 0.0), 0.18, 0.22)
	for wheel: Vector2 in [Vector2(-half.x * 0.46, 1.35), Vector2(half.x * 0.46, 1.1)]:
		_great_wheel(work, Vector3(wheel.x, high - 0.72, 0.0), wheel.y)
	for board: int in 15:
		var x: float = lerpf(-half.x, half.x, (board + 0.5) / 15.0)
		for side: float in [-1.0, 1.0]:
			if work.rng.randf() < 0.42:
				continue
			work.beam(
				Vector3(x, high + 1.62, side * 0.05), Vector3(x, high - 0.22, side * half.y * 1.1),
				work.size.x / 15.0 - 0.03, 0.035, Vector3.RIGHT
			)


## A wheel that lies flat, its rim of straight pieces, the ropes' groove in it.
static func _great_wheel(work: KitWork, hub: Vector3, out: float) -> void:
	for piece: int in WHEEL_SIDES:
		var a: Vector2 = Vector2.from_angle(TAU * piece / WHEEL_SIDES) * out
		var b: Vector2 = Vector2.from_angle(TAU * (piece + 1) / WHEEL_SIDES) * out
		work.iron(hub + Vector3(a.x, 0.0, a.y), hub + Vector3(b.x, 0.0, b.y), 0.16, 0.12, Vector3.UP)
		if piece % 2 == 0:
			work.iron(hub, hub + Vector3(a.x, 0.0, a.y), 0.09, 0.07, Vector3.UP)
	work.pole(
		hub - Vector3.UP * 0.3, hub + Vector3.UP * 0.5, 0.13, 0.13, Vector2(0.1, 0.1), true,
		SceneryMaterials.IRON, 8
	)


## A tray in its hanger. `size.y` is the way from its foot up to the rope.
static func _tray(work: KitWork) -> void:
	var floor_y: float = 0.12
	work.beam(
		Vector3(-work.size.x * 0.5, floor_y, 0.0), Vector3(work.size.x * 0.5, floor_y, 0.0),
		work.size.z, 0.14, Vector3.BACK
	)
	if work.shape % 3 != 0:
		var block: Vector3 = Vector3(1.0 + 0.1 * (work.shape % 4), 0.5, 0.74)
		work.dressed(
			Vector3(0.06, floor_y + 0.3, 0.0), block, Basis(Vector3.UP, 0.08 * work.shape), true
		)
	var hook: Vector3 = Vector3(0.0, work.size.y, 0.0)
	for end: float in [-1.0, 1.0]:
		var foot: Vector3 = Vector3(end * work.size.x * 0.46, floor_y, 0.0)
		for side: float in [-0.5, 0.5]:
			work.iron(
				foot + Vector3(0.0, -0.06, side * work.size.z),
				Vector3(end * 0.3, hook.y - 0.55, side * 0.12), 0.05, 0.05
			)
		work.pole(
			hook + Vector3(end * 0.26, 0.05, -0.05), hook + Vector3(end * 0.26, 0.05, 0.05), 0.15,
			0.15, Vector2(0.1, 0.1), true, SceneryMaterials.IRON, WHEEL_SIDES
		)
	work.iron(hook + Vector3(-0.36, 0.0, 0.1), hook + Vector3(0.36, 0.0, 0.1), 0.12, 0.05, Vector3.UP)
	work.iron(hook + Vector3(0.0, 0.0, 0.1), hook + Vector3(0.0, -0.6, 0.0), 0.1, 0.06)
	work.iron(
		hook + Vector3(-0.32, -0.58, 0.0), hook + Vector3(0.32, -0.58, 0.0), 0.1, 0.28, Vector3.UP
	)


## One that has come down: tipped on its edge in the ash, its stone beside it.
static func _tray_down(work: KitWork) -> void:
	var turn: Basis = Basis(Vector3.RIGHT, 0.62) * Basis(Vector3.BACK, 0.12)
	var middle: Vector3 = Vector3(0.0, 0.32, 0.0)
	var along: Vector3 = turn.x * work.size.x * 0.5
	work.beam(middle - along, middle + along, work.size.z, 0.14, turn.z)
	for end: float in [-1.0, 1.0]:
		work.iron(
			middle + along * end * 0.92 + turn.z * 0.4, middle + along * end * 0.5 - turn.z * 0.62,
			0.05, 0.05, Vector3.UP, false
		)
	work.dressed(Vector3(0.35, 0.2, 1.0), Vector3(1.0, 0.66, 0.7), Basis(Vector3.UP, 0.4), true)
