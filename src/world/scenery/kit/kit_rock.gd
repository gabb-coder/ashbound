class_name KitRock
extends RefCounted
## One block of the bedrock: up to three beds laid over each other, each
## broken off along its own joints and a little further back than the one
## under it. Its broken faces are upright and end in edges; dirt lies in the
## corner where a bed rests on the next. Which corners are broken off is one of
## a few chances (KitWork.SHAPES); its size may be any.

## Points round each bed, and how square it is seen from above: 2 is an oval.
const ROUND: int = 14
const SQUARE: float = 6.0
## The most it is out of that shape, a share of its half width: from bed to
## bed, and from the top of one to its foot.
const OUT_OF_SHAPE: float = 0.07
const OUT_OF_TRUE: float = 0.025
## Each bed stands so far back from the one under it, a share again: hardly at
## all on its sheer side, far on the opposite one. And here and there a corner
## of it is gone, over a joint or two.
const BACK: Vector2 = Vector2(0.01, 0.17)
const BACK_VARIES: float = 0.045
const CORNER_GONE: Vector2 = Vector2(0.08, 0.14)
## No bed is much thinner than this, m: what is low is one alone. Where one
## ends and the next begins, shares of the height; and how
## uneven that is, m, and how much higher at one end than at the other.
const LEAST_BED: float = 0.62
const TWO_BEDS: Vector2 = Vector2(0.48, 0.64)
const THREE_BEDS: Vector4 = Vector4(0.3, 0.42, 0.64, 0.76)
const UNEVEN: float = 0.04
const TILTS: float = 0.08
## Its foot is so far under its own ground, m.
const DOWN: float = 0.345
## The rubbed upper edge, m, and how far the ledges fall outward, m.
const RUBBED: Vector2 = Vector2(0.1, 0.09)
const LEDGE_FALLS: float = 0.05
## What is solid of a bed, as a share of its narrowest width; and how much less
## wide that is where it goes all the way across.
const SOLID_SHARE: float = 0.98
const WITHOUT_CORNER: float = 0.72
## Two faces that turn further than this from each other meet in an edge.
const JOINT: float = 0.62
## How dark it is in a corner under a bed, at the foot, and on a face.
const IN_CORNER: float = 0.42
const AT_FOOT: float = 0.5
const DIRT: Color = Color(0.5, 0.45, 0.4)


## One bed: its edge above and its foot, seen from above, point by point; and
## the height of either.
class Bed:
	var edge: PackedVector3Array = PackedVector3Array()
	var foot: PackedVector3Array = PackedVector3Array()


static func build(work: KitWork) -> void:
	var beds: Array[Bed] = _beds(work)
	# The highest first: it stands for the whole rock where one box does.
	for number: int in range(beds.size() - 1, -1, -1):
		_make_solid(work, beds[number])
	if work.is_drawn:
		_draw(work, beds)


## The lowest first. All of it from the chances of the shape alone, so that
## what is solid is known without drawing it.
static func _beds(work: KitWork) -> Array[Bed]:
	var tops: PackedFloat32Array = [1.0]
	var many: int = floori(work.size.y / LEAST_BED)
	if many == 2:
		tops = [work.rng.randf_range(TWO_BEDS.x, TWO_BEDS.y), 1.0]
	elif many > 2:
		tops = [
			work.rng.randf_range(THREE_BEDS.x, THREE_BEDS.y),
			work.rng.randf_range(THREE_BEDS.z, THREE_BEDS.w), 1.0,
		]
	var turn: float = work.rng.randf() * TAU / ROUND
	var out: PackedFloat32Array = PackedFloat32Array()
	for point: int in ROUND:
		out.append(1.0 - work.rng.randf_range(0.0, OUT_OF_SHAPE))
	var sheer: float = work.rng.randf() * TAU
	var beds: Array[Bed] = []
	var low: float = -DOWN
	for number: int in tops.size():
		var bed: Bed = Bed.new()
		var high: float = tops[number] * work.size.y
		var gone: int = work.rng.randi() % ROUND
		var gone_by: float = work.rng.randf_range(CORNER_GONE.x, CORNER_GONE.y)
		if number == 0:
			gone_by *= 0.4
		var tilt: Vector2 = Vector2.ZERO if number == tops.size() - 1 else (
			Vector2.RIGHT.rotated(work.rng.randf() * TAU) * TILTS
		)
		for point: int in ROUND:
			if number > 0:
				var away: float = 0.5 - 0.5 * cos(turn + TAU * point / ROUND - sheer)
				out[point] -= lerpf(BACK.x, BACK.y, away) + work.rng.randf() * BACK_VARIES
			var share: float = out[point]
			var off: int = posmod(point - gone, ROUND)
			if off < 2:
				share -= gone_by
			var way: Vector2 = _on_square(turn + TAU * point / ROUND)
			var half: Vector2 = Vector2(work.size.x, work.size.z) * 0.5
			var rough: float = work.rng.randf_range(-UNEVEN, UNEVEN) if high < work.size.y else (
				work.rng.randf_range(-UNEVEN, 0.0)
			)
			var above: Vector2 = way * half * share
			var below: Vector2 = way * half * (
				share + work.rng.randf_range(-OUT_OF_TRUE, OUT_OF_TRUE * 1.6)
			)
			bed.edge.append(Vector3(above.x, high + rough + tilt.dot(way), above.y))
			bed.foot.append(Vector3(below.x, low, below.y))
		beds.append(bed)
		low = high
	return beds


## The point of a square with round corners that lies `angle` round it, from
## +z over +x, its sides 1 from the middle.
static func _on_square(angle: float) -> Vector2:
	var way: Vector2 = Vector2(sin(angle), cos(angle))
	return way / pow(
		pow(absf(way.x), SQUARE) + pow(absf(way.y), SQUARE), 1.0 / SQUARE
	)


## Two boxes across each other that lie within a bed, down to the foot of the
## rock: one alone would stand out of it at every corner.
static func _make_solid(work: KitWork, bed: Bed) -> void:
	var low: Vector2 = Vector2(-INF, -INF)
	var high: Vector2 = Vector2(INF, INF)
	for point: Vector3 in bed.edge:
		# A point near a corner of the plan bounds neither side.
		if absf(point.x) * work.size.z > absf(point.z) * work.size.x:
			if point.x > 0.0:
				high.x = minf(high.x, point.x)
			else:
				low.x = maxf(low.x, point.x)
		elif point.z > 0.0:
			high.y = minf(high.y, point.z)
		else:
			low.y = maxf(low.y, point.z)
	var top: float = bed.edge[0].y
	for point: Vector3 in bed.edge:
		top = maxf(top, point.y)
	var middle: Vector2 = (low + high) * 0.5
	var wide: Vector2 = (high - low) * SOLID_SHARE
	for corner: Vector2 in [Vector2(1.0, WITHOUT_CORNER), Vector2(WITHOUT_CORNER, 1.0)]:
		work.solid(
			Vector3(middle.x, (top - DOWN) * 0.5, middle.y),
			Vector3(wide.x * corner.x, top + DOWN, wide.y * corner.y), KitWork.STONE
		)


static func _draw(work: KitWork, beds: Array[Bed]) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.ROCK)
	var tint: Color = work.stone_tint * by.rng.randf_range(0.85, 1.0)
	by.tint = tint
	by.burn = work.burn * 0.3
	var first: int = by.corner_count()
	var tones: Dictionary[Vector3, float] = {}
	for number: int in beds.size():
		var bed: Bed = beds[number]
		if number > 0:
			for point: int in ROUND:
				bed.foot[point].y = beds[number - 1].edge[point].y + LEDGE_FALLS
		_faces(by, bed.edge, bed.foot)
		for point: Vector3 in bed.foot:
			tones[point] = IN_CORNER if number > 0 else AT_FOOT
		if number > 0:
			by.tint = tint * DIRT
			_faces(by, bed.foot, beds[number - 1].edge)
			by.tint = tint
	_cap(by, beds[-1].edge)
	by.shade(first, func(at: Vector3) -> float: return tones.get(at, 1.0))


## A band between two rings, its faces smooth and split where the rock breaks.
static func _faces(by: KitMesh, above: PackedVector3Array, below: PackedVector3Array) -> void:
	var breaks: PackedInt32Array = PackedInt32Array()
	for point: int in ROUND:
		var before: Vector3 = below[point] - below[posmod(point - 1, ROUND)]
		var after: Vector3 = below[(point + 1) % ROUND] - below[point]
		if Vector2(before.x, before.z).angle_to(Vector2(after.x, after.z)) < -JOINT or (
			Vector2(before.x, before.z).angle_to(Vector2(after.x, after.z)) > JOINT
		):
			breaks.append(point)
	if breaks.is_empty():
		breaks.append(0)
	for index: int in breaks.size():
		var from: int = breaks[index]
		var to: int = breaks[(index + 1) % breaks.size()]
		if to <= from:
			to += ROUND
		var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
		for point: int in range(from, to + 1):
			rows[0].append(above[point % ROUND])
			rows[1].append(below[point % ROUND])
		by.skin(rows)


## Its upper side: the rubbed edge, and a crown that is not quite level.
static func _cap(by: KitMesh, edge: PackedVector3Array) -> void:
	var rim: PackedVector3Array = PackedVector3Array()
	var middle: Vector3 = Vector3.ZERO
	for point: Vector3 in edge:
		var inward: Vector2 = Vector2(point.x, point.z).normalized() * RUBBED.x * by.rng.randf_range(
			0.6, 1.8
		)
		rim.append(point + Vector3(-inward.x, RUBBED.y * by.rng.randf_range(0.7, 1.0), -inward.y))
		middle += rim[-1] / ROUND
	_faces(by, rim, edge)
	var first: int = by.corner_count()
	for point: int in range(0, ROUND, 2):
		by.quad(rim[point], middle, rim[(point + 2) % ROUND], rim[(point + 1) % ROUND])
	by.face(first, func(at: Vector3) -> Vector3:
		return (Vector3.UP * 2.0 + (at - middle) * 0.5).normalized())
