class_name KitLifting
extends RefCounted
## What heavy stone was lifted with: sheerlegs, a derrick with timber stays,
## a gantry over the road, and what hangs from them.

const MODULES: Dictionary[StringName, Vector3] = {
	&"three_legs": Vector3(3.6, 6.8, 3.6), &"derrick": Vector3(9.0, 13.0, 9.0),
	&"derrick_jib": Vector3(8.0, 0.9, 0.9), &"gantry": Vector3(13.0, 9.6, 3.6),
	&"hung_slab": Vector3(2.2, 7.5, 1.1), &"winch": Vector3(1.2, 1.2, 1.0),
}
const RAISED: Array[StringName] = [&"hung_slab"]
const ROPE: float = 0.022


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"three_legs": _sheerlegs(work)
		&"derrick": _derrick(work)
		&"derrick_jib": _jib(work)
		&"gantry": _gantry(work)
		&"hung_slab": _hung_slab(work)
		&"winch": winch(work, Transform3D.IDENTITY)


## Three poles lashed at the head, a block and an empty hook.
static func _sheerlegs(work: KitWork) -> void:
	work.fittings = SceneryMaterials.TIMBER
	var head: Vector3 = Vector3(0.0, work.size.y - 0.35, 0.0)
	var out: float = work.size.x * 0.5
	for leg: int in 3:
		var angle: float = TAU * leg / 3.0 + 0.35
		var foot: Vector3 = Vector3(sin(angle) * out, -0.25, cos(angle) * out)
		var way: Vector3 = (head - foot).normalized()
		work.pole(
			foot, head + way * (0.3 + leg * 0.12), 0.14, 0.1,
			Vector2(work.burn * 0.2, work.burn * (0.6 + leg * 0.3))
		)
	for turn: int in 4:
		work.pole(
			head + Vector3(-0.2, -0.16 + turn * 0.08, 0.05),
			head + Vector3(0.2, -0.12 + turn * 0.08, -0.05), 0.03, 0.03, Vector2(0.4, 0.4), false,
			SceneryMaterials.TIMBER, 5
		)
	_tackle(work, head - Vector3.UP * 0.15, work.size.y * 0.42)


## A rope down from `at`, a block on it and a hook.
static func _tackle(work: KitWork, at: Vector3, down: float) -> void:
	var foot: Vector3 = at - Vector3.UP * down
	for side: float in [-0.07, 0.07]:
		work.pole(
			at + Vector3(side * 0.6, 0.0, 0.0), foot + Vector3(side, 0.3, 0.0), ROPE, ROPE,
			Vector2(0.3, 0.6), false, SceneryMaterials.TIMBER, 4
		)
	work.iron(foot + Vector3(0.0, 0.36, 0.0), foot, 0.2, 0.12)
	for turn: int in 4:
		var a: float = PI * 1.35 * turn / 4.0
		var b: float = PI * 1.35 * (turn + 1) / 4.0
		var middle: Vector3 = foot - Vector3.UP * 0.12
		work.iron(
			middle + Vector3(sin(a), cos(a), 0.0) * 0.1,
			middle + Vector3(sin(b), cos(b), 0.0) * 0.1, 0.035, 0.045, Vector3.BACK, false
		)


## A mast on a stone, held by three long timber stays; the jib has burnt
## through at its heel and is gone from it (derrick_jib).
static func _derrick(work: KitWork) -> void:
	var high: float = work.size.y
	work.dressed(Vector3(0.0, -0.06, 0.0), Vector3(1.5, 0.7, 1.5), Basis(Vector3.UP, 0.2), false)
	work.pole(
		Vector3(0.0, 0.3, 0.0), Vector3(0.12, high, 0.0), 0.24, 0.16,
		Vector2(work.burn * 0.3, work.burn), true, SceneryMaterials.TIMBER, 8
	)
	for y: float in [0.75, 1.5, high - 0.6]:
		work.pole(
			Vector3(0.0, y, 0.0), Vector3(0.0, y + 0.12, 0.0), 0.27 - y * 0.006, 0.27 - y * 0.006,
			Vector2(0.2, 0.2), false, work.fittings, 8
		)
	var out: float = work.size.x * 0.5
	for stay: int in 3:
		var angle: float = TAU * stay / 3.0 + 0.5
		var foot: Vector3 = Vector3(sin(angle) * out, 0.0, cos(angle) * out)
		work.beam(
			foot, Vector3(0.1, high - 0.5, 0.0), 0.2, 0.22, Vector3.RIGHT,
			Vector2(work.burn * 0.3, work.burn)
		)
		work.dressed(
			foot * 1.02 + Vector3.UP * 0.02, Vector3(1.1, 0.46, 0.9), Basis(Vector3.UP, angle),
			false
		)
	# The gooseneck where the jib's foot turned, and its rope still down the mast.
	work.iron(
		Vector3(0.0, 1.0, 0.16), Vector3(0.0, 1.0, 0.42), 0.16, 0.1, Vector3.RIGHT, false
	)
	work.pole(
		Vector3(0.12, high - 0.7, 0.2), Vector3(0.1, 1.3, 0.36), ROPE, ROPE, Vector2(0.2, 0.2),
		false, SceneryMaterials.TIMBER, 4
	)
	winch(work, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.12, -1.05)))
	work.dressed(Vector3(0.0, -0.12, -1.05), Vector3(1.3, 0.5, 0.9), Basis.IDENTITY, false)


## The fallen jib: a trussed boom on its side, one end burnt away.
static func _jib(work: KitWork) -> void:
	var half: float = work.size.x * 0.5
	var ends: Vector2 = Vector2(1.0, work.burn * 0.4)
	for corner: Vector2 in [Vector2(-0.3, 0.12), Vector2(0.3, 0.12), Vector2(0.0, 0.5)]:
		work.beam(
			Vector3(-half, corner.y * 0.55 + 0.06, corner.x * 0.4),
			Vector3(half * 0.1, corner.y, corner.x), 0.15, 0.15, Vector3.BACK,
			Vector2(1.0, work.burn), false
		)
		work.beam(
			Vector3(half * 0.08, corner.y, corner.x),
			Vector3(half, corner.y * 0.45 + 0.1, corner.x * 0.3), 0.15, 0.15, Vector3.BACK,
			Vector2(work.burn, ends.y), false
		)
	work.solid(Vector3(0.0, 0.28, 0.0), Vector3(work.size.x * 0.66, 0.6, 0.56), KitWork.WOOD)
	for index: int in 7:
		var x: float = (index / 6.0 - 0.5) * work.size.x * 0.7
		work.beam(
			Vector3(x, 0.16, -0.26), Vector3(x + 0.35, 0.46, 0.0), 0.06, 0.05, Vector3.RIGHT,
			Vector2(-1.0, -1.0), false
		)
		work.beam(
			Vector3(x + 0.35, 0.46, 0.0), Vector3(x + 0.7, 0.16, 0.26), 0.06, 0.05, Vector3.RIGHT,
			Vector2(-1.0, -1.0), false
		)
	work.iron(
		Vector3(half - 0.2, 0.1, 0.0), Vector3(half + 0.1, 0.34, 0.0), 0.3, 0.12, Vector3.BACK,
		false
	)


## Two A-frames and a beam between, a crab on it that ran from end to end.
## `size`: the span, how high its top is, how far its feet stand apart.
static func _gantry(work: KitWork) -> void:
	var half: float = work.size.x * 0.5
	var out: float = work.size.z * 0.5
	var high: float = work.size.y - 0.6
	for side: float in [-1.0, 1.0]:
		var x: float = side * half
		for leg: float in [-1.0, 1.0]:
			work.beam(
				Vector3(x, -0.3, leg * out), Vector3(x, high, leg * 0.12), 0.34, 0.36,
				Vector3.RIGHT, Vector2(work.burn * 0.3, work.burn)
			)
			work.dressed(Vector3(x, 0.02, leg * out), Vector3(0.8, 0.5, 0.8), Basis.IDENTITY, false)
			work.beam(
				Vector3(x, high * 0.66, leg * 0.3),
				Vector3(x - side * high * 0.28, high + 0.02, 0.0), 0.2, 0.2, Vector3.BACK
			)
		for y: float in [0.3, 0.66]:
			var wide: float = out * (1.0 - y) + 0.12
			work.beam(
				Vector3(x, high * y, -wide), Vector3(x, high * y, wide), 0.2, 0.24, Vector3.UP
			)
	work.beam(
		Vector3(-half - 0.8, high + 0.26, 0.0), Vector3(half + 0.8, high + 0.26, 0.0), 0.42, 0.52,
		Vector3.BACK, Vector2(work.burn * 0.4, minf(work.burn * 1.4, 1.0))
	)
	for side: float in [-0.14, 0.14]:
		work.iron(
			Vector3(-half - 0.6, high + 0.55, side), Vector3(half + 0.6, high + 0.55, side), 0.06,
			0.07, Vector3.BACK, false
		)
	# The crab, at rest where it was left.
	var at: float = -work.size.x * 0.12
	for wheel: float in [-0.35, 0.35]:
		work.iron(
			Vector3(at + wheel - 0.13, high + 0.7, 0.0),
			Vector3(at + wheel + 0.13, high + 0.7, 0.0), 0.26, 0.5, Vector3.UP, false
		)
	work.beam(
		Vector3(at - 0.6, high + 0.84, 0.0), Vector3(at + 0.6, high + 0.84, 0.0), 0.5, 0.12,
		Vector3.BACK
	)


## A slab in its sling, as it hung when the work stopped. Its foot is the
## lower side of the slab, `size.y` the way up to what it hangs from.
static func _hung_slab(work: KitWork) -> void:
	var tilt: Basis = Basis(Vector3.BACK, 0.14)
	work.dressed(Vector3(0.0, 0.3, 0.0), Vector3(work.size.x, 0.28, work.size.z), tilt, true, true)
	var hook: Vector3 = Vector3(0.0, 1.9, 0.0)
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = Vector3(0.0, 0.3, 0.0) + tilt * Vector3(
			side * work.size.x * 0.32, 0.0, 0.0
		)
		for z: float in [-1.0, 1.0]:
			work.pole(
				at + Vector3(0.0, 0.1, z * work.size.z * 0.5), hook, 0.02, 0.02, Vector2(0.1, 0.1),
				false, work.fittings, 4
			)
		work.iron(
			at + tilt * Vector3(0.0, -0.16, -work.size.z * 0.5 - 0.02),
			at + tilt * Vector3(0.0, -0.16, work.size.z * 0.5 + 0.02), 0.05, 0.02, Vector3.RIGHT,
			false
		)
	work.iron(hook + Vector3(0.0, 0.5, 0.0), hook, 0.24, 0.14)
	for side: float in [-0.08, 0.08]:
		work.pole(
			hook + Vector3(side, 0.4, 0.0), Vector3(side * 0.7, work.size.y, 0.0), ROPE, ROPE,
			Vector2(0.2, 0.2), false, SceneryMaterials.TIMBER, 4
		)


## A drum between two cheeks, a cog and a crank. One box, low enough for an
## animal to get at whoever climbs onto it.
static func winch(work: KitWork, frame: Transform3D) -> void:
	work.solid(frame * Vector3(0.0, 0.46, 0.0), Vector3(0.96, 1.08, 0.7), KitWork.WOOD, frame.basis)
	for side: float in [-0.42, 0.42]:
		work.beam(
			frame * Vector3(side, 0.0, -0.36), frame * Vector3(side, 1.0, 0.0), 0.06, 0.1,
			frame.basis.x, Vector2(-1.0, -1.0), false
		)
		work.beam(
			frame * Vector3(side, 0.0, 0.36), frame * Vector3(side, 1.0, 0.0), 0.06, 0.1,
			frame.basis.x, Vector2(-1.0, -1.0), false
		)
	work.pole(
		frame * Vector3(-0.4, 0.74, 0.0), frame * Vector3(0.4, 0.74, 0.0), 0.17, 0.17,
		Vector2(0.4, 0.4), false, SceneryMaterials.TIMBER, 9
	)
	work.pole(
		frame * Vector3(0.45, 0.74, 0.0), frame * Vector3(0.5, 0.74, 0.0), 0.3, 0.3,
		Vector2(0.2, 0.2), false, work.fittings, 12
	)
	work.iron(
		frame * Vector3(0.5, 0.74, 0.0), frame * Vector3(0.62, 0.74, 0.0), 0.04, 0.04, Vector3.UP,
		false
	)
	work.iron(
		frame * Vector3(0.61, 0.74, 0.0), frame * Vector3(0.61, 1.06, 0.14), 0.04, 0.03,
		frame.basis.x, false
	)
	work.beam(
		frame * Vector3(-0.42, 0.24, 0.0), frame * Vector3(0.42, 0.24, 0.0), 0.08, 0.08, Vector3.UP,
		Vector2(-1.0, -1.0), false
	)
