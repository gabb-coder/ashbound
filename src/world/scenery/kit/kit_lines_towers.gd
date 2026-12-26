class_name KitLinesTowers
extends RefCounted
## What the quarries' ropeway hung from: the usual timber tower, and what is
## left of one that came down. KitLinesPosts has the towers of other builds.
##
## In all of them the line runs along x; the two ropes lie on saddles at the
## ends of the crosshead, `size.y` up and ARM to either side.

const MODULES: Dictionary[StringName, Vector3] = {
	&"line_tower": Vector3(3.6, 12.0, 3.4),
	&"line_stump": Vector3(3.6, 4.0, 3.4), &"line_down": Vector3(10.0, 0.95, 3.4),
}
const RAISED: Array[StringName] = []
## The builds that carry a rope.
const TOWERS: Array[StringName] = [
	&"line_tower", &"line_bent", &"line_mast", &"line_pier",
]
## From the middle of the line to either rope, m.
const ARM: float = 1.45
## The rope that hauls runs this far under the one that carries, m.
const HAUL_UNDER: float = 0.95
## Nothing lies across at a height somebody could climb on to, m.
const LOWEST_LEDGE: float = 2.5
const POST: float = 0.27
const BRACE: float = 0.15
const RUNG_EVERY: float = 0.5
const WHEEL_SIDES: int = 10


static func build(work: KitWork, module: StringName) -> void:
	var half: Vector2 = Vector2(work.size.x, work.size.z) * 0.5
	match module:
		&"line_tower":
			trestle(work, half, 0.0, true)
			head(work, 0.5)
		&"line_stump": _stump(work, half)
		&"line_down": _down(work)


## Four legs that lean in to one another from `foot` up, tied and braced in
## tiers. Its lowest tier stays open along the line, for whoever walks through.
static func trestle(work: KitWork, half: Vector2, foot: float, has_ladder: bool) -> void:
	var high: float = work.size.y - 0.45
	var top: Vector2 = Vector2(0.42, 0.62)
	var legs: Array[Vector2] = [
		Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0),
	]
	var burnt: Vector2 = Vector2(work.burn * 0.8, work.burn * 0.3)
	var at: Callable = func(leg: Vector2, y: float) -> Vector3:
		var out: Vector2 = half.lerp(top, clampf((y - foot) / (high - foot), 0.0, 1.0)) * leg
		return Vector3(out.x, y, out.y)
	for leg: Vector2 in legs:
		work.beam(
			at.call(leg, foot) - Vector3.UP * (0.25 if foot == 0.0 else 0.0), at.call(leg, high),
			POST, POST, Vector3.RIGHT, burnt
		)
		if foot == 0.0:
			work.dressed(
				at.call(leg, 0.0) + Vector3.UP * 0.1, Vector3(0.8, 0.86, 0.8),
				Basis(Vector3.UP, work.rng.randf_range(-0.2, 0.2))
			)
	# A plate over each pair of legs, for the head to lie on.
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(-0.66, high + 0.03, side * top.y), Vector3(0.66, high + 0.03, side * top.y),
			0.28, 0.24, Vector3.BACK
		)
	var tiers: PackedFloat32Array = [foot + (LOWEST_LEDGE + 0.2 if foot == 0.0 else 0.3)]
	var count: int = maxi(roundi((high - tiers[0]) / 3.2), 1)
	for tier: int in count:
		tiers.append(lerpf(tiers[0], high - 0.2, float(tier + 1) / count))
	for tier: int in tiers.size():
		for side: int in 4:
			work.beam(
				at.call(legs[side], tiers[tier]), at.call(legs[(side + 1) % 4], tiers[tier]),
				BRACE, 0.2, Vector3.RIGHT if side % 2 == 1 else Vector3.BACK
			)
		if tier + 1 == tiers.size():
			break
		for side: int in 4:
			var other: Vector2 = legs[(side + 1) % 4]
			var turned: bool = (side + tier) % 2 == 0
			# One in some of them has fallen out.
			var is_out: bool = work.rng.randf() < 0.14
			for cross: int in 2 if side % 2 == 0 else 1:
				if is_out and cross == 0:
					continue
				var rises: bool = turned == (cross == 0)
				work.beam(
					at.call(legs[side] if rises else other, tiers[tier]),
					at.call(other if rises else legs[side], tiers[tier + 1]), BRACE, 0.09,
					Vector3.RIGHT if side % 2 == 1 else Vector3.BACK
				)
	if foot == 0.0:
		for side: int in [1, 3]:
			for rises: bool in [false, true]:
				work.beam(
					at.call(legs[side if rises else (side + 1) % 4], 0.45),
					at.call(legs[(side + 1) % 4 if rises else side], tiers[0]), BRACE, 0.09,
					Vector3.RIGHT
				)
	if has_ladder:
		ladder(
			work, (at.call(legs[0], 0.05) + at.call(legs[1], 0.05)) * 0.5 - Vector3.BACK * 0.22,
			(at.call(legs[0], high) + at.call(legs[1], high)) * 0.5 - Vector3.BACK * 0.22
		)


static func ladder(work: KitWork, from: Vector3, to: Vector3) -> void:
	var up: Vector3 = (to - from).normalized()
	for side: float in [-0.14, 0.14]:
		var off: Vector3 = Vector3.RIGHT * side
		work.beam(from + off, to + off, 0.08, 0.07, Vector3.RIGHT)
	for rung: int in floori(from.distance_to(to) / RUNG_EVERY):
		if work.rng.randf() < 0.16:
			continue
		var at: Vector3 = from + up * (rung + 0.6) * RUNG_EVERY
		work.beam(
			at - Vector3.RIGHT * 0.14, at + Vector3.RIGHT * 0.14, 0.04, 0.045, Vector3.UP,
			Vector2(-1.0, -1.0), false
		)


## The two beams across the line that all hangs from, their struts, the
## saddles the ropes lie on and the wheels the hauling rope ran over.
static func head(work: KitWork, apart: float) -> void:
	var y: float = work.size.y - 0.3
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(side * apart * 0.5, y, -ARM - 0.35), Vector3(side * apart * 0.5, y, ARM + 0.35),
			0.2, 0.3, Vector3.RIGHT
		)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(0.0, y - 1.7, side * 0.5), Vector3(0.0, y - 0.1, side * (ARM + 0.05)), 0.16,
			0.16, Vector3.RIGHT
		)
		var saddle: Vector3 = Vector3(0.0, work.size.y, side * ARM)
		work.iron(
			saddle + Vector3(-0.5, -0.1, 0.0), saddle + Vector3(0.5, -0.1, 0.0), 0.16, 0.16,
			Vector3.UP
		)
		for wheel: float in [-0.34, 0.34]:
			var hub: Vector3 = saddle + Vector3(wheel, -HAUL_UNDER - 0.24, 0.0)
			work.pole(
				hub - Vector3.BACK * 0.06, hub + Vector3.BACK * 0.06, 0.24, 0.24,
				Vector2(0.1, 0.1), true, SceneryMaterials.IRON, WHEEL_SIDES
			)
		work.iron(
			saddle + Vector3(-0.5, -HAUL_UNDER - 0.24, side * 0.1),
			saddle + Vector3(0.5, -HAUL_UNDER - 0.24, side * 0.1), 0.1, 0.05, Vector3.UP
		)
		work.iron(
			saddle + Vector3(0.0, -HAUL_UNDER - 0.24, side * 0.12),
			saddle + Vector3(0.0, -0.4, side * 0.12), 0.09, 0.05
		)


## What stays of a tower whose upper half has gone: broken legs, one tie.
static func _stump(work: KitWork, half: Vector2) -> void:
	for leg: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var foot: Vector3 = Vector3(leg.x * half.x, 0.0, leg.y * half.y)
		var high: float = work.size.y * work.rng.randf_range(0.42, 1.0)
		var head: Vector3 = Vector3(foot.x * 0.78, high, foot.z * 0.8)
		work.beam(
			foot - Vector3.UP * 0.25, head, POST, POST, Vector3.RIGHT, Vector2(work.burn, 0.9)
		)
		work.dressed(foot + Vector3.UP * 0.1, Vector3(0.8, 0.86, 0.8))
		var splinter: Vector3 = head - Vector3.UP * 0.12
		work.beam(
			splinter + Vector3(0.05, 0.0, 0.04), splinter + Vector3(0.09, 0.42, 0.06), 0.1, 0.08,
			Vector3.RIGHT, Vector2(1.0, 1.0)
		)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(-half.x, 0.4, side * half.y), Vector3(half.x * 0.86, 1.5, side * half.y * 0.92),
			BRACE, 0.09, Vector3.BACK
		)


## A tower that lies on its side, pressed flat by its own fall: two legs on
## the ground, two over them, its crosshead at the far end (+x).
static func _down(work: KitWork) -> void:
	var half: float = work.size.x * 0.5
	var ends: Vector2 = Vector2(work.burn, work.burn * 0.4)
	for side: float in [-1.0, 1.0]:
		work.beam(
			Vector3(-half, 0.1, side * work.size.z * 0.42), Vector3(half * 0.94, 0.12, side * 0.5),
			POST, 0.24, Vector3.BACK, ends, false
		)
		work.beam(
			Vector3(-half * 0.9, 0.78, side * 0.62), Vector3(half * 0.6, 0.26, side * 0.34), POST,
			0.24, Vector3.BACK, ends
		)
	for index: int in 7:
		var x: float = (index / 6.0 - 0.46) * work.size.x * 0.84
		var wide: float = lerpf(0.44, 0.2, index / 6.0) * work.size.z
		var turned: float = 1.0 if index % 2 == 0 else -1.0
		work.beam(
			Vector3(x, 0.2, -wide), Vector3(x + turned * 0.7, 0.2, wide), BRACE, 0.09, Vector3.UP,
			Vector2(-1.0, -1.0), false
		)
	for x: float in [-half * 0.8, -half * 0.3]:
		work.beam(
			Vector3(x, 0.02, -work.size.z * 0.36), Vector3(x + 0.3, 0.72, -0.3), BRACE, 0.12,
			Vector3.RIGHT
		)
	work.beam(
		Vector3(half * 0.92, 0.0, -ARM * 0.6), Vector3(half * 0.8, 0.86, ARM * 0.9), 0.2, 0.28,
		Vector3.RIGHT
	)
