class_name KitGround
extends RefCounted
## What is made of the ground itself, always built up on it: heaps and
## mounds, ash the wind has laid down, garden beds.

const MODULES: Dictionary[StringName, Vector3] = {
	&"mound": Vector3(8.0, 1.4, 7.4), &"ash_drift": Vector3(2.6, 0.28, 1.2),
	&"clamp": Vector3(4.2, 2.1, 4.2),
	&"garden_bed": Vector3(4.6, 0.18, 1.3),
}
const RAISED: Array[StringName] = []
## Earth and ash have no edges: what is solid of them keeps this far inside.
const SOFT: Array[StringName] = [&"mound", &"clamp"]
## How much narrower the top of a heap is, from far off.
const NARROWS: float = 0.8
const ROUND: int = 12
const RINGS: int = 5
## A mound is wide and low enough to be walked up from every side, by an animal
## as by a man. Its solid steps are no higher than either goes up without
## going round (NavBakeSettings.agent_max_climb), and so they begin at the
## ground and not where other things do (KitWork.SOLID_FROM).
const WALKED_UP: Array[StringName] = [&"mound"]
const STEP: float = 0.2
## The solid steps of a heap, which stops whoever comes at it, m.
const HEAP_STEP: float = 0.4
## The last step is this far under the crest, and all of them go this far
## down into the ground, m.
const CREST: float = 0.05
const FOOT: float = 0.3
## A bank of dust is drawn with whatever the module has already, for the ash
## hides nearly all of it: a material of its own would be a draw call for it.
const DRAWN_WITH: Array[StringName] = [
	SceneryMaterials.CLOTH, KitWork.DRESSED, SceneryMaterials.ROCK, SceneryMaterials.MASONRY,
	SceneryMaterials.BARK, SceneryMaterials.TIMBER,
]
## Ash falls in between stones: so much of the usual lies on a heap of them.
const STONE_ASH: float = 0.35
const DUST: Color = Color(0.27, 0.25, 0.23)
## The last rings of a bank, how far out: it runs out thinly into the ground,
## here further than there, and has no rim to it. Then how deep the last one
## lies in the ground, m, and how far in the bank gives way at the most.
const THIN: Vector2 = Vector2(0.88, 1.0)
const THIN_FOOT: float = 0.07
const RAGGED: float = 0.36
## The same across a drift, from one side to the other.
const DRIFT_ACROSS: PackedFloat32Array = [-1.12, -0.88, -0.5, 0.0, 0.5, 0.88, 1.12]
## How much lighter and darker ash lies from place to place.
const BLOTCHED: float = 0.2
## Earth is drawn with the rock's photo, which is pale: these make soil of it.
const PEAT: Color = Color(0.26, 0.19, 0.15)
const TURF: Color = Color(0.46, 0.37, 0.29)


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"mound": mound(work, Vector3.ZERO, work.size, KitWork.DIRT, STEP)
		&"ash_drift": _drift(work)
		&"clamp": _clamp(work)
		&"garden_bed": _bed(work)


## How high a mound is, `out` of the way (0 to 1) from its middle to its rim.
static func mound_height(out: float) -> float:
	return (1.0 - out) * (1.0 + 0.7 * out)


## Low and drawn only: what gathers under and round things that lie there.
static func bank(work: KitWork, at: Vector3, measure: Vector3) -> void:
	work.reach(at + Vector3.UP * measure.y * 0.5, measure)
	if not work.is_drawn:
		return
	var by: KitMesh = work.one_of(DRAWN_WITH)
	var first: int = by.corner_count()
	_dome(by, at, measure, DUST, 1, true)
	_blotch(by, first)


## Ash is not one even grey: grit and soot have blown in with it.
static func _blotch(by: KitMesh, first: int) -> void:
	by.shade(first, func(point: Vector3) -> float:
		return 1.0 + BLOTCHED * sin(point.x * 5.1 + point.z * 2.3) * sin(point.z * 6.7 - point.x * 1.9)
	)


## A heap of loose stuff. `of` decides what it is drawn as, too, and `step`
## (STEP or HEAP_STEP) whether it is walked up.
static func mound(
	work: KitWork, at: Vector3, measure: Vector3, of: SurfaceMaterial, step: float = HEAP_STEP
) -> void:
	work.reach(at + Vector3.UP * measure.y * 0.5, measure * Vector3(1.1, 1.12, 1.1))
	_solid_steps(work, at, measure, of, step)
	var plain: ScenerySolid = ScenerySolid.make(
		Transform3D(Basis.IDENTITY, at + Vector3.UP * measure.y * 0.5), measure * 0.5, of
	)
	plain.narrows = NARROWS
	work.plains.append(plain)
	if not work.is_drawn:
		return
	if of == KitWork.STONE:
		var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
		var ash: float = by.ash
		by.ash *= STONE_ASH
		_dome(by, at, measure, work.stone_tint * 0.6, 1)
		by.ash = ash
	else:
		_dome(work.mesh(SceneryMaterials.ROCK), at, measure, TURF, 1)


## Boxes with their corners on the oval the heap is at the height of each step:
## one across a stair, which is trodden; two for a heap, which is seen.
static func _solid_steps(
	work: KitWork, at: Vector3, measure: Vector3, of: SurfaceMaterial, step: float
) -> void:
	var first: float = step if step == STEP else KitWork.SOLID_FROM
	var last: float = maxf(measure.y - CREST, first)
	var count: int = ceili((last - first) / step - 0.01) + 1
	for index: int in count:
		var top: float = minf(first + index * step, last)
		var out: float = _out_at(minf((top - step * 0.4) / measure.y, 0.9))
		for corner: float in ([PI / 4.0] if step == STEP else [PI / 6.0, PI / 3.0]):
			work.solids.append(
				ScenerySolid.make(
					Transform3D(Basis.IDENTITY, at + Vector3.UP * (top - FOOT) * 0.5),
					Vector3(
						cos(corner) * out * measure.x, top + FOOT, sin(corner) * out * measure.z
					) * 0.5, of
				)
			)


## How far out a mound is `share` (0 to 1) of its height: mound_height the
## other way round.
static func _out_at(share: float) -> float:
	return (sqrt(0.09 + 2.8 * (1.0 - share)) - 0.3) / 1.4


static func _dome(
	by: KitMesh, at: Vector3, measure: Vector3, tint: Color, from_ring: int,
	is_thin: bool = false
) -> void:
	by.tint = tint
	by.burn = 0.0
	var rows: Array[PackedVector3Array] = []
	var stray: PackedFloat32Array = PackedFloat32Array()
	var foot: float = -THIN_FOOT if is_thin else -0.25
	for index: int in ROUND:
		var way_in: float = by.rng.randf_range(0.86, 1.08)
		stray.append(way_in - (RAGGED * (1.08 - way_in) if is_thin else 0.0))
	for ring: int in RINGS + 1:
		var row: PackedVector3Array = PackedVector3Array()
		var out: float = 0.02 if ring == 0 else float(ring) / RINGS
		if is_thin and ring >= RINGS - 1:
			out = THIN[ring - RINGS + 1]
		for index: int in ROUND + 1:
			var angle: float = TAU * index / ROUND
			var wide: float = out * lerpf(1.0, stray[index % ROUND], out)
			var high: float = mound_height(out) * measure.y * (
				1.0 + (
					stray[(index + ring * 5) % ROUND] - 0.97
				) * (0.0 if ring < from_ring else 0.5)
			)
			row.append(
				at + Vector3(
					sin(angle) * wide * measure.x * 0.5, high if ring < RINGS else foot,
					cos(angle) * wide * measure.z * 0.5
				)
			)
		rows.append(row)
	var first: int = by.corner_count()
	by.skin(rows)
	_seen_from_above(by, first)


## Lays the photo on from above, as on anything this flat: counted along each
## ring it would be pulled into streaks between a short one and a long one.
static func _seen_from_above(by: KitMesh, first: int) -> void:
	for index: int in range(first, by.corner_count()):
		var normal: Vector3 = by._normals[index]
		by._uvs[index] = Vector2(by._vertices[index].x, by._vertices[index].z)
		by._ways[index] = (Vector3.RIGHT - normal * normal.x).normalized()


## Ash behind something the wind met: steep where it stands, long drawn out
## toward +x.
static func _drift(work: KitWork) -> void:
	work.reach(Vector3(0.0, work.size.y * 0.5, 0.0), work.size)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.CLOTH)
	by.tint = DUST
	by.burn = 0.0
	by.ash = 1.0
	var rows: Array[PackedVector3Array] = []
	var along: int = 8
	for side: float in DRIFT_ACROSS:
		var points: PackedVector3Array = PackedVector3Array()
		for column: int in along + 1:
			var share: float = float(column) / along
			var high: float = pow(sin(PI * pow(share, 0.45)), 1.2) * maxf(1.0 - side * side, 0.0)
			var wide: float = lerpf(0.9, 0.4, share) * work.size.z * 0.5
			wide *= 1.0 - RAGGED * (0.5 + 0.5 * sin(column * 2.1 + side * 3.0 + work.shape))
			points.append(
				Vector3(
					(share - 0.5) * work.size.x, high * work.size.y - (THIN_FOOT if high < 0.01 else 0.0),
					side * wide + sin(share * 3.0 + work.shape) * 0.08 * work.size.z
				)
			)
		rows.append(points)
	var first: int = by.corner_count()
	by.skin(rows)
	_blotch(by, first)


## A charcoal burner's heap: poles stacked on end under turf, one side fallen
## in and open, the wood in it turned to coal.
static func _clamp(work: KitWork) -> void:
	mound(work, Vector3.ZERO, work.size, KitWork.DIRT)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.ROCK)
	# Turves laid over it like scales, slipping.
	for index: int in 46:
		var angle: float = by.rng.randf() * TAU
		if absf(wrapf(angle - 0.6, -PI, PI)) < 0.55:
			continue
		var out: float = sqrt(by.rng.randf_range(0.05, 1.0))
		var outward: Vector3 = Vector3(sin(angle), 0.0, cos(angle))
		by.tint = TURF * by.rng.randf_range(0.55, 0.95)
		by.burn = by.rng.randf_range(0.0, 0.45)
		by.box(
			outward * out * work.size.x * 0.5 + Vector3.UP * (
				mound_height(out) * work.size.y + 0.02
			),
			Vector3(0.55, 0.12, 0.42),
			Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, 0.35 + out * 0.45), KitMesh.Cut.HEWN
		)
	var open: Basis = Basis(Vector3.UP, 0.6)
	for index: int in 13:
		var across: float = (index - 6) * 0.17
		var low: float = 0.36 - absf(across) * 0.12
		var foot: Vector3 = open * Vector3(
			across, 0.0, work.size.x * low + by.rng.randf_range(-0.1, 0.16)
		)
		var head: Vector3 = open * Vector3(
			across * 0.55, work.size.y * by.rng.randf_range(0.6, 0.86), work.size.x * 0.13
		)
		work.pole(foot, head, 0.085, 0.06, Vector2(0.95, 1.0), false, SceneryMaterials.TIMBER, 5)
	KitRubble.strewn(work, open * Vector3(0.0, 0.0, work.size.x * 0.5), Vector3(1.5, 0.2, 1.1), 0.4)


## A vegetable bed: earth held by boards, its rows still to be seen.
static func _bed(work: KitWork) -> void:
	var half: Vector3 = work.size * 0.5
	work.reach(Vector3(0.0, half.y, 0.0), work.size + Vector3(0.1, 0.06, 0.1))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.ROCK)
	by.tint = PEAT
	by.burn = 0.2
	by.ash = work.ash * 0.6
	var rows: Array[PackedVector3Array] = []
	for row: int in 13:
		var points: PackedVector3Array = PackedVector3Array()
		for column: int in 7:
			points.append(
				Vector3(
					(column / 6.0 - 0.5) * work.size.x * 0.98,
					work.size.y * (
						0.86 if row % 4 == 2 else 0.52 if row % 4 == 0 else 0.7
					) + by.rng.randf_range(-0.012, 0.012),
					(row / 12.0 - 0.5) * work.size.z * 0.96
				)
			)
		rows.append(points)
	by.skin(rows)
	for side: float in [-1.0, 1.0]:
		var sag: float = by.rng.randf_range(-0.05, 0.05)
		work.beam(
			Vector3(-half.x, half.y - 0.02, side * half.z),
			Vector3(half.x, half.y - 0.02, side * (half.z + sag)), work.size.y + 0.1, 0.035,
			Vector3.UP, Vector2(work.burn, by.rng.randf_range(0.2, 0.95)), false
		)
		work.beam(
			Vector3(side * half.x, half.y - 0.02, -half.z),
			Vector3(side * half.x, half.y - 0.02, half.z), work.size.y + 0.08, 0.035, Vector3.UP,
			Vector2(-1, -1), false
		)
