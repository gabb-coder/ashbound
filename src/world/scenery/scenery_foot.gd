class_name SceneryFoot
extends RefCounted
## How one piece meets ground that is not level. What is only drawn (a bank of
## rubble, a drift of ash, a hurdle blown over) lies as the ground lies: tilted
## with it, its rim let in all round. So does a trunk that fell, as the
## scatter's logs do (ScatterStand.LYING), and a heap or a stone that came down: to
## sink one far enough for a hillside would bury it. Everything else that is solid stays upright and
## goes into the slope until its lower side is in the ground.
##
## Nothing goes so deep that it is gone: what is still clear then, stands on
## ground its place should not have been given.

## Solid, and yet turned with the ground it lies on.
const LYING: Array[StringName] = [&"trunk_down", &"rubble_heap", &"block_rough"]
## Drawn from their own y 0 up, whatever is solid of them under that.
const FOOTLESS: Array[StringName] = [
	&"block_sawn", &"slab_stack", &"kerb_stack", &"tiles", &"peat_stack",
	&"cornice_row", &"root_plate",
]
## What stands upright is mostly made of boxes: how much further out the ground
## is looked at under their corners.
const SHARP: float = 1.3
const ROCK: StringName = &"rock"
## Where the ground is looked at, as shares of half a piece's length and
## thickness: on its four sides, and nearly at its corners, for few pieces
## have sharp ones.
const ROUND: PackedVector2Array = [
	Vector2(0.94, 0.0), Vector2(0.72, 0.72), Vector2(0.0, 0.94), Vector2(-0.72, 0.72),
	Vector2(-0.94, 0.0), Vector2(-0.72, -0.72), Vector2(0.0, -0.94), Vector2(0.72, -0.72),
]
## And on the long sides of what is longer than this, m.
const LONG: float = 3.0
const ALONG: PackedVector2Array = [
	Vector2(0.38, 0.94), Vector2(-0.38, 0.94), Vector2(0.38, -0.94), Vector2(-0.38, -0.94),
]
## How far a foot may be clear of the ground it stands on, m: a stone's
## thickness, which grass and ash hide.
const CLEAR: float = 0.04
## No more than this share of its height goes into the ground for a slope, or
## for ground that is uneven under something that lies.
const DEEPEST: float = 0.42
const LYING_DEEPEST: float = 0.6
## The rim of what lies is this far under its own foot already, m
## (KitGround.THIN_FOOT).
const LET_IN: float = 0.06
## What begins this little over the lowest of it is a part of its foot too, m.
const LOWER_PART: float = 0.3


## Whether `piece` lies on the ground as that is, and is not upright.
static func is_lying(piece: SceneryPiece) -> bool:
	if LYING.has(piece.module):
		return true
	return SceneryKit.solids(piece).is_empty() and not SceneryKit.is_raised(piece.module)


## Its length and thickness, m, whether or not it was made to measure.
static func measure(piece: SceneryPiece) -> Vector3:
	return SceneryKit.usual_size(piece.module) if piece.size == Vector3.ONE else piece.size


## The ground a piece covers as it was made to measure, however it is tilted:
## the middle of it (x, z), and from there the way to the middle of its end and
## to that of its side, in the frame `piece.at` is in, m.
static func footprint(piece: SceneryPiece) -> Transform2D:
	var made: Vector3 = measure(piece)
	var box: AABB = AABB(Vector3(-made.x * 0.5, 0.0, -made.z * 0.5), made)
	var heading: Vector2 = Vector2(piece.at.basis.x.x, piece.at.basis.x.z).normalized()
	var level: Basis = ScatterStand.upright(Vector3.UP, heading)
	var there: AABB = Transform3D(level.transposed() * piece.at.basis, Vector3.ZERO) * box
	var middle: Vector3 = piece.at.origin + level * there.get_center()
	var along: Vector3 = level.x * there.size.x * 0.5
	var across: Vector3 = level.z * there.size.z * 0.5
	return Transform2D(
		Vector2(along.x, along.z), Vector2(across.x, across.z), Vector2(middle.x, middle.z)
	)


## Whether two footprints lie over each other anywhere.
static func overlap(one: Transform2D, other: Transform2D) -> bool:
	var between: Vector2 = other.origin - one.origin
	for side: Vector2 in [one.x, one.y, other.x, other.y]:
		var reach: float = (
			absf(one.x.dot(side)) + absf(one.y.dot(side))
			+ absf(other.x.dot(side)) + absf(other.y.dot(side))
		)
		if absf(between.dot(side)) > reach:
			return false
	return true


## Where a piece that lies goes, in the frame it was given in (`frame` is
## that one, canonical and upright): on the plane that fits the ground under
## its rim best, and as much deeper as that is uneven.
static func lying(
	piece: SceneryPiece, frame: Transform3D, ground: TerrainGenerator
) -> Transform3D:
	var stood: Transform3D = frame * piece.at
	var half: Vector3 = measure(piece) * 0.5
	var heading: Vector2 = Vector2(stood.basis.x.x, stood.basis.x.z).normalized()
	var level: Basis = ScatterStand.upright(Vector3.UP, heading)
	var along: Vector3 = level.x
	var across: Vector3 = level.z
	var shares: PackedVector2Array = ROUND + ALONG if half.x * 2.0 > LONG else ROUND
	var heights: PackedFloat32Array = PackedFloat32Array()
	var mean: float = 0.0
	var rise: Vector2 = Vector2.ZERO
	var spread: Vector2 = Vector2.ZERO
	for share: Vector2 in shares:
		var off: Vector2 = Vector2(share.x * half.x, share.y * half.z)
		var at: Vector3 = stood.origin + along * off.x + across * off.y
		var height: float = ground.ground_height(at.x, at.z)
		heights.append(height)
		mean += height / shares.size()
		rise += off * height
		spread += off * off
	rise /= spread
	var deepest: float = 0.0
	for index: int in shares.size():
		var off: Vector2 = Vector2(shares[index].x * half.x, shares[index].y * half.z)
		deepest = maxf(deepest, mean + rise.dot(off) - heights[index])
	var down: float = clampf(deepest - LET_IN, 0.0, half.y * 2.0 * LYING_DEEPEST)
	var up: Vector3 = (Vector3.UP - along * rise.x - across * rise.y).normalized()
	# Whatever tilt its recipe gave it comes on top of the ground's.
	var turned: Basis = (
		ScatterStand.upright(up, heading) * level.transposed() * stood.basis
	).orthonormalized()
	var height_there: float = mean - down + piece.at.origin.y
	return frame.affine_inverse() * Transform3D(
		turned, Vector3(stood.origin.x, height_there, stood.origin.z)
	)


## The highest the level ground of its recipe may go under an upright piece
## (canonical, m) for its lower side not to be seen from below; but no deeper
## than DEEPEST lets it.
static func highest(
	piece: SceneryPiece, frame: Transform3D, ground: TerrainGenerator
) -> float:
	var stood: Transform3D = frame * piece.at
	var foot: AABB = _foot(piece)
	var middle: Vector3 = foot.get_center()
	var least: float = INF
	for index: int in ROUND.size():
		var share: Vector2 = ROUND[index] * (SHARP if index % 2 == 1 else 1.0)
		var at: Vector3 = stood.basis * Vector3(
			middle.x + share.x * foot.size.x * 0.5, foot.position.y,
			middle.z + share.y * foot.size.z * 0.5
		)
		var height: float = ground.ground_height(stood.origin.x + at.x, stood.origin.z + at.z)
		least = minf(least, height - at.y + CLEAR - piece.at.origin.y)
	var own: float = ground.ground_height(stood.origin.x, stood.origin.z)
	return maxf(least, own - measure(piece).y * DEEPEST)


## The lower part of what is solid of it and at least as wide as it was made,
## in its own frame.
static func _foot(piece: SceneryPiece) -> AABB:
	var upright: SceneryPiece = SceneryPiece.make(
		piece.module, Transform3D.IDENTITY, piece.size, piece.variety, piece.burn, piece.ash
	)
	var boxes: Array[AABB] = []
	var low: float = 0.0
	for solid: ScenerySolid in SceneryKit.solids(upright):
		var box: AABB = solid.at * AABB(-solid.half, solid.half * 2.0)
		boxes.append(box)
		low = minf(low, box.position.y)
	var made: Vector3 = measure(piece)
	var foot: AABB = AABB(Vector3(-made.x * 0.5, low, -made.z * 0.5), Vector3(made.x, 0.0, made.z))
	for box: AABB in boxes:
		if box.position.y <= low + LOWER_PART:
			foot = foot.merge(box)
	if FOOTLESS.has(piece.module):
		foot.position.y = 0.0
	return foot
