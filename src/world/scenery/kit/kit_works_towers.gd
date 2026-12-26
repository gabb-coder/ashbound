class_name KitWorksTowers
extends RefCounted
## The works yard's great stacks: blocks taller than a man, laid in courses,
## leaning now and broken off at the head. The level has their solid core
## already; this is the stone it is faced with, within a hand's breadth of it,
## and what is left of the courses above it, out of anybody's reach.

const MODULES: Dictionary[StringName, Vector3] = {
	&"stone_tower": Vector3(4.0, 6.0, 4.0), &"tower_crown": Vector3(5.0, 2.2, 5.0),
	&"tower_strap": Vector3(5.0, 0.16, 5.0),
}
const RAISED: Array[StringName] = [&"stone_tower", &"tower_crown", &"tower_strap"]

## How tall a course is and how long a stone, m.
const COURSE: Vector2 = Vector2(0.72, 1.24)
const LONG: float = 1.75
## The first stone at a corner reaches far along one side and little along the
## next, and the other way round in the course above, m.
const BOND: Vector2 = Vector2(1.55, 0.8)
## How far stones stand proud of the core, m; at a corner alike on both sides.
const PROUD: Vector2 = Vector2(0.02, 0.085)
## A stone here and there has dropped out, most under the broken head.
const GONE_LOW: float = 0.015
const GONE_HIGH: float = 0.2
## A corner's edge is chamfered, and knocked off where somebody could reach.
const CORNER: Vector2 = Vector2(0.03, 0.075)
const CORNER_CHIP: float = 0.15
## From here on, m, only the faces of the stones are drawn, and all flat:
## nobody comes near enough to see into the joints.
const PLAIN_FROM: float = 5.0
## Up there the stones are larger than below by so much.
const UP_THERE: float = 1.25
const ROUGH_SHARE: float = 0.24
const STRAP_OUT: float = 0.1


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"stone_tower": _tower(work)
		&"tower_crown": _crown(work)
		&"tower_strap": _strap(work)


## A side's frame: 0 looks to +z, then on round to the left of who looks at it.
static func side(size: Vector3, index: int) -> Transform3D:
	var turn: Basis = Basis(Vector3.UP, PI * 0.5 * index)
	var out: float = size.z if index % 2 == 0 else size.x
	return Transform3D(turn, turn.z * out * 0.5)


static func _tower(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3(0.24, 0.1, 0.24))
	work.plains.append(ScenerySolid.make(
		Transform3D(Basis.IDENTITY, Vector3.UP * size.y * 0.5), size * 0.5, KitWork.STONE
	))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	var course: int = 0
	var y: float = -0.4
	while y < size.y - 0.05:
		var tall: float = by.rng.randf_range(COURSE.x, COURSE.y) * (
			1.0 if y < PLAIN_FROM else UP_THERE
		)
		if size.y - y - tall < COURSE.x * 0.6:
			tall = size.y - y
		_course(work, by, course, Vector2(y, y + tall))
		y += tall
		course += 1


## One ring of stones, from `up.x` to `up.y`.
static func _course(work: KitWork, by: KitMesh, course: int, up: Vector2) -> void:
	var size: Vector3 = work.size
	var share: float = clampf(up.y / size.y, 0.0, 1.0)
	var gone: float = lerpf(GONE_LOW, GONE_HIGH, pow(share, 5.0))
	var proud: PackedFloat32Array = PackedFloat32Array()
	var tints: PackedColorArray = PackedColorArray()
	var burns: PackedFloat32Array = PackedFloat32Array()
	var edges: PackedFloat32Array = PackedFloat32Array()
	for corner: int in 4:
		proud.append(by.rng.randf_range(PROUD.x, PROUD.y))
		KitWorksStone.colour(work, by, 0.62, work.soot(share))
		tints.append(by.tint)
		burns.append(by.burn)
		for end: int in 2:
			var is_knocked: bool = by.rng.randf() < 0.3
			edges.append(CORNER_CHIP if is_knocked else by.rng.randf_range(CORNER.x, CORNER.y))
	for index: int in 4:
		var face: Transform3D = side(size, index)
		var half: float = (size.x if index % 2 == 0 else size.z) * 0.5
		var next: int = (index + 1) % 4
		var bond: Vector2 = BOND if (course + index) % 2 == 0 else Vector2(BOND.y, BOND.x)
		var from: float = -half + bond.x * by.rng.randf_range(0.85, 1.15)
		var to: float = half - bond.y * by.rng.randf_range(0.85, 1.15)
		by.tint = tints[index]
		by.burn = burns[index]
		_corner(by, face, half, up, from, proud[index], edges.slice(index * 2, index * 2 + 2), true)
		by.tint = tints[next]
		by.burn = burns[next]
		_corner(by, face, half, up, to, proud[next], edges.slice(next * 2, next * 2 + 2), false)
		var ends: PackedFloat32Array = KitWorksStone.cuts(
			by.rng, from, to, LONG * (1.0 if up.x < PLAIN_FROM else UP_THERE)
		)
		for stone: int in ends.size() - 1:
			if by.rng.randf() < gone:
				KitWorksStone.colour_behind(work, by, 0.8, work.soot(share))
				KitWorksStone.plain(
					by, face, Vector2(ends[stone], up.x), Vector2(ends[stone + 1], up.y),
					KitWorksStone.LEAST_PROUD
				)
				continue
			KitWorksStone.colour(work, by, 0.62, work.soot(share))
			var out: float = by.rng.randf_range(PROUD.x, PROUD.y) * 0.8
			if up.x > PLAIN_FROM:
				KitWorksStone.plain(
					by, face, Vector2(ends[stone], up.x), Vector2(ends[stone + 1], up.y), out
				)
				continue
			KitWorksStone.square(
				by, face, Vector2(ends[stone], up.x), Vector2(ends[stone + 1], up.y), out,
				by.rng.randf() < ROUGH_SHARE
			)


## The end of a course at a corner of the tower, out as far as the stone
## stands proud on the other side too. `is_left`: at the left of the face,
## which draws the corner's own edge for both.
static func _corner(
	by: KitMesh, face: Transform3D, half: float, up: Vector2, inner: float, proud: float,
	edges: PackedFloat32Array, is_left: bool
) -> void:
	var way: float = -1.0 if is_left else 1.0
	var joint: float = KitWorksStone.JOINT
	var out: float = half + proud
	var y1: float = up.y - joint
	var y0: float = up.x + joint
	var slope: float = by.rng.randf_range(0.02, 0.045)
	# On the face: the inner edge, then the corner's.
	var high: Vector3 = face * Vector3(way * (out - edges[0]), y1 - slope, proud)
	var low: Vector3 = face * Vector3(way * (out - edges[1]), y0 + slope, proud)
	var in_high: Vector3 = face * Vector3(inner + way * (joint + slope), y1 - slope, proud)
	var in_low: Vector3 = face * Vector3(inner + way * (joint + slope), y0 + slope, proud)
	var sunk: float = -KitWorksStone.SUNK
	var back_high: Vector3 = face * Vector3(inner + way * joint, y1, sunk)
	var back_low: Vector3 = face * Vector3(inner + way * joint, y0, sunk)
	var end_high: Vector3 = face * Vector3(way * half, y1, sunk)
	var end_low: Vector3 = face * Vector3(way * half, y0, sunk)
	var uv: Vector2 = Vector2(by.rng.randf(), by.rng.randf()) * 5.0
	if not is_left:
		by.quad(in_high, high, low, in_low, uv)
		if up.x > PLAIN_FROM:
			return
		by.quad(back_high, end_high, high, in_high, uv)
		by.quad(in_low, low, end_low, back_low, uv)
		by.quad(back_low, back_high, in_high, in_low, uv)
		return
	by.quad(high, in_high, in_low, low, uv)
	var beside: Vector3 = face * Vector3(-out, y1 - slope, proud - edges[0])
	var under: Vector3 = face * Vector3(-out, y0 + slope, proud - edges[1])
	by.quad(beside, high, low, under, uv)
	if up.x > PLAIN_FROM:
		return
	by.quad(end_high, back_high, in_high, high, uv)
	by.quad(low, in_low, back_low, end_low, uv)
	by.quad(in_high, back_high, back_low, in_low, uv)
	by.quad(end_high, end_high, high, beside, uv)
	by.quad(under, low, end_low, end_low, uv)


## What still stands of the courses over the core: a rim of blocks round an
## empty middle, high on one side and gone on the other.
static func _crown(work: KitWork) -> void:
	var size: Vector3 = work.size
	var thick: float = minf(1.0, size.x * 0.24)
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3(0.2, 0.3, 0.2))
	var highest: float = work.rng.randf() * TAU
	for index: int in 4:
		var turn: Basis = Basis(Vector3.UP, PI * 0.5 * index)
		var long: float = (size.x if index % 2 == 0 else size.z)
		var out: float = (size.z if index % 2 == 0 else size.x) * 0.5
		var ends: PackedFloat32Array = KitWorksStone.cuts(
			work.rng, -long * 0.5, long * 0.5 - thick, 1.35
		)
		for stone: int in ends.size() - 1:
			var middle: float = (ends[stone] + ends[stone + 1]) * 0.5
			var at: Vector3 = turn * Vector3(middle, 0.0, out - thick * 0.5)
			var lean: float = 0.5 + 0.5 * cos(atan2(at.x, at.z) - highest)
			var high: float = size.y * (0.1 + 0.9 * pow(lean, 1.5)) * work.rng.randf_range(
				0.6, 1.05
			)
			if high < 0.22:
				continue
			# From afar each pile is one box, or its upper stones hang in the air.
			work.plains.append(ScenerySolid.make(
				Transform3D(turn, at + Vector3.UP * (high * 0.5 - 0.06)),
				Vector3(ends[stone + 1] - ends[stone], high + 0.12, thick) * 0.5, KitWork.STONE
			))
			var y: float = -0.12
			while high - y > 0.34:
				var tall: float = minf(work.rng.randf_range(0.62, 0.95), high - y)
				var narrower: float = 1.0 if y < 0.0 else work.rng.randf_range(0.72, 1.0)
				put_block(work, at + Vector3.UP * (y + tall * 0.5), Vector3(
					(ends[stone + 1] - ends[stone]) * narrower - 0.03, tall - 0.02, thick
				), turn * Basis(Vector3.UP, work.rng.randf_range(-0.05, 0.05)))
				y += tall


## One loose block of it.
static func put_block(work: KitWork, at: Vector3, measure: Vector3, turn: Basis) -> void:
	work.solid(at, measure, KitWork.STONE, turn)
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWorksStone.STONE)
	KitWorksStone.colour(work, by, 0.6, work.soot(1.0))
	by.box(at, measure, turn, KitMesh.Cut.WORN, true)


## An iron band round it, let into nothing but held by its own wedges: one
## side has sprung.
static func _strap(work: KitWork) -> void:
	var size: Vector3 = work.size
	work.reach(Vector3.UP * size.y * 0.5, size + Vector3(0.4, 0.1, 0.4))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(SceneryMaterials.IRON)
	var sprung: int = work.shape % 4
	for index: int in 4:
		var face: Transform3D = side(size, index)
		var half: float = (size.x if index % 2 == 0 else size.z) * 0.5 + STRAP_OUT
		by.tint = Color.WHITE * by.rng.randf_range(0.55, 0.8)
		var from: float = -half
		if index == sprung:
			from = half * by.rng.randf_range(-0.2, 0.3)
			by.box(
				face * Vector3(from - 0.4, size.y * 0.3, STRAP_OUT + 0.1),
				Vector3(0.9, size.y, 0.014), face.basis * Basis.from_euler(
					Vector3(0.0, 0.26, 0.12)
				),
				KitMesh.Cut.SHARP, true
			)
		by.box(
			face * Vector3((from + half) * 0.5, size.y * 0.5, STRAP_OUT + 0.007),
			Vector3(half - from + 0.014, size.y, 0.014), face.basis, KitMesh.Cut.SHARP, true
		)
		# Its wedge, and the bolts it is held to the stone with.
		for x: float in [-0.62, 0.0, 0.62]:
			var at: float = x * half
			if at > from:
				by.box(
					face * Vector3(at, size.y * 0.5, STRAP_OUT + 0.03),
					Vector3(0.07, 0.07, 0.05), face.basis, KitMesh.Cut.WORN
				)
