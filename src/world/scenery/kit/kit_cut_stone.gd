class_name KitCutStone
extends RefCounted
## What a mason dressed: single stones, whole masses of them with the joints
## showing (a plinth, a string course, a coping), and the wet that stands in
## whatever goes down into the ground.

## What cut stone turns to where the rain comes at it, more or less of it on
## each stone.
const WEATHERED: Color = Color(0.86, 0.88, 0.90)
## Darkest and palest stone of one wall.
const TONES: Vector2 = Vector2(0.36, 0.5)
## Half of a joint, m, and how far behind the faces its mortar lies.
const JOINT: float = 0.01
const MORTAR_IN: float = 0.02
const MORTAR: float = 0.13
## Stones this long, m, more or less.
const LONG: float = 0.95
const UNEVEN: Vector2 = Vector2(0.72, 1.28)
## A mass wider than this is two stones wide at its ends, m.
const ONE_STONE: float = 1.3
## How dark a stone is at the ground, and up to where, m.
const DAMP: float = 0.58
const DAMP_TO: float = 0.75
## Only what goes down further than this stands in the wet, m.
const STANDS_IN: float = -0.05


static func colour(work: KitWork, by: KitMesh) -> void:
	by.tint = work.stone_tint.lerp(WEATHERED, by.rng.randf_range(0.15, 0.65))
	by.tint *= by.rng.randf_range(TONES.x, TONES.y)
	by.burn = work.burn * by.rng.randf_range(0.05, 0.4)


## Darkens what was written since `first`, if it stands in the ground.
static func stand_in_wet(work: KitWork, by: KitMesh, first: int, foot: float) -> void:
	if work.is_raised or foot > STANDS_IN:
		return
	by.shade(first, func(at: Vector3) -> float:
		return lerpf(DAMP, 1.0, smoothstep(0.0, DAMP_TO, at.y))
	)


## `measure` of dressed stones in courses about `tall` high, upright and square
## to the module, solid as one. The joints of one course lie over the middles
## of the next.
static func mass(
	work: KitWork, centre: Vector3, measure: Vector3, tall: float, is_solid: bool = true,
	is_closed: bool = false
) -> void:
	if is_solid:
		work.solid(centre, measure, KitWork.STONE)
	else:
		work.reach(centre, measure)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWork.DRESSED)
	var first: int = by.corner_count()
	by.tint = work.stone_tint * MORTAR
	by.burn = 0.0
	by.box(
		centre, measure - Vector3.ONE * MORTAR_IN * 2.0, Basis.IDENTITY, KitMesh.Cut.SHARP, is_closed
	)
	var is_along_x: bool = measure.x >= measure.z
	var long: float = measure.x if is_along_x else measure.z
	var wide: float = measure.z if is_along_x else measure.x
	var courses: int = maxi(roundi(measure.y / tall), 1)
	for course: int in courses:
		# No joint under the lowest or over the highest: it would be a black line.
		var low: float = (float(course) / courses - 0.5) * measure.y
		var high: float = low + measure.y / courses
		low += JOINT if course > 0 else 0.0
		high -= JOINT if course < courses - 1 else 0.0
		var at: float = -long * 0.5
		var step: float = LONG * (0.5 if course % 2 == 1 else 1.0)
		while at < long * 0.5 - 0.01:
			step *= by.rng.randf_range(UNEVEN.x, UNEVEN.y)
			if long * 0.5 - at - step < LONG * 0.4:
				step = long * 0.5 - at
			var is_end: bool = at < -long * 0.5 + 0.01 or at + step > long * 0.5 - 0.01
			var parts: int = 2 if is_end and wide > ONE_STONE else 1
			for part: int in parts:
				var across: float = ((part + 0.5) / parts - 0.5) * wide
				var off: Vector2 = Vector2(at + step * 0.5, across)
				var span: Vector2 = Vector2(step, wide / parts)
				if not is_along_x:
					off = Vector2(off.y, off.x)
					span = Vector2(span.y, span.x)
				colour(work, by)
				by.box(
					centre + Vector3(off.x, (low + high) * 0.5, off.y),
					Vector3(span.x - JOINT * 2.0, high - low, span.y - JOINT * 2.0),
					Basis.IDENTITY, KitMesh.Cut.WORN, is_closed
				)
			at += step
			step = LONG
	stand_in_wet(work, by, first, centre.y - measure.y * 0.5)
