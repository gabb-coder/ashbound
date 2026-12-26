class_name KitHamletJoinery
extends RefCounted
## What a mason and a joiner put round and into the holes of a house wall: the
## dressed stones, the frames, and the shutters and doors of a house that was
## left shut. In the frame of a bay, as in KitHamletBay.

## How deep shutters and doors lie in the wall of a house that is shut, m: no
## deeper than what is drawn may be off what is solid.
const RECESS: float = 0.09
## Paint that has seen fifty summers: dull red, dull green, off-white, tar. It
## lies thin on the wood, whose own photo shows through: they are factors on it.
const PAINTS: Array[Color] = [
	Color(0.72, 0.4, 0.34), Color(0.44, 0.58, 0.45), Color(1.0, 0.98, 0.88),
	Color(0.36, 0.46, 0.55),
]
## So many of its boards have some paint left.
const PAINTED: float = 0.75
## How far dressed stone stands out of the wall round it, m.
const PROUD: float = 0.025
## How high the stones beside a hole are, and how far a long and a short one
## go into the wall, m.
const JAMB: Vector2 = Vector2(0.28, 0.54)
const LONG_AND_SHORT: Vector2 = Vector2(0.36, 0.21)
const FRAME: Color = Color(0.40, 0.37, 0.34)


## The dressed stones round the hole: a lintel, a sill, long and short ones up
## its sides. They stand a little proud of both faces, `deep` in all, round
## the middle `z`.
static func dressings(
	work: KitWork, frame: Transform3D, gap: Rect2, z: float, deep: float, is_door: bool
) -> void:
	var turn: Basis = frame.basis
	var middle: float = gap.get_center().x
	var is_wide: bool = gap.size.x > 1.6
	var lintel: float = 0.3 if is_wide else 0.24
	if is_wide:
		# Too wide for one stone: a baulk of oak carries the wall.
		work.beam(
			frame * Vector3(gap.position.x - 0.08, gap.end.y + lintel * 0.5, z),
			frame * Vector3(gap.end.x + 0.08, gap.end.y + lintel * 0.5, z), deep, lintel,
			turn.z, Vector2(-1.0, -1.0), false
		)
	else:
		work.dressed(
			frame * Vector3(middle, gap.end.y + lintel * 0.5, z),
			Vector3(gap.size.x + 0.46, lintel, deep), turn, false, true
		)
	if not is_door:
		work.dressed(
			frame * Vector3(middle, gap.position.y - 0.06, z),
			Vector3(gap.size.x + 0.24, 0.12, deep + 0.1), turn, false, true
		)
	var low: float = maxf(gap.position.y, 0.0)
	# Its own chances: whoever lays the bays out must not notice what is drawn.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([work.shape, snappedf(frame.origin.x, 0.1), snappedf(frame.origin.y, 0.1)])
	for side: float in [-1.0, 1.0]:
		var edge: float = gap.end.x if side > 0.0 else gap.position.x
		var y: float = low
		var is_long: bool = side > 0.0
		while y < gap.end.y - 0.02:
			var tall: float = rng.randf_range(JAMB.x, JAMB.y)
			if is_wide:
				# Its posts are of few and tall stones.
				tall *= 1.6
			if gap.end.y - y - tall < JAMB.x:
				tall = gap.end.y - y
			var long: float = LONG_AND_SHORT.x if is_long else LONG_AND_SHORT.y
			if is_wide:
				# So much is left of the bay beside it.
				long = 0.1
			long *= rng.randf_range(KitDressings.RAGGED, 1.0)
			work.dressed(
				frame * Vector3(edge + side * long * 0.5, y + tall * 0.5, z),
				Vector3(long, tall - 0.012, deep - rng.randf_range(0.0, PROUD)), turn, false
			)
			y += tall
			is_long = not is_long


## What is left of a window's or a door's frame, rotten and dark.
static func frame_left(
	work: KitWork, frame: Transform3D, gap: Rect2, z: float, is_door: bool
) -> void:
	var low: float = maxf(gap.position.y, 0.0)
	var thick: float = 0.08
	var inset: float = thick * 0.5
	var made: Array[PackedVector2Array] = [
		[Vector2(gap.position.x + inset, low), Vector2(gap.position.x + inset, gap.end.y)],
		[Vector2(gap.end.x - inset, low), Vector2(gap.end.x - inset, gap.end.y)],
		[
			Vector2(gap.position.x + inset, gap.end.y - inset),
			Vector2(gap.end.x - inset, gap.end.y - inset),
		],
	]
	if not is_door:
		made.append(PackedVector2Array([
			Vector2(gap.position.x + inset, low + inset), Vector2(gap.end.x - inset, low + inset),
		]))
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	var gone: int = by.rng.randi() % (made.size() * 2)
	for index: int in made.size():
		if index == gone:
			continue
		_bar(work, frame, made[index][0], made[index][1], z, Vector2(thick, thick), FRAME)


## A window that is boarded or shuttered, a door that is nailed: `paint` is
## what colour it had.
static func shut(
	work: KitWork, frame: Transform3D, gap: Rect2, paint: Color, is_door: bool
) -> void:
	var low: float = maxf(gap.position.y, -0.35)
	var area: Rect2 = Rect2(gap.position.x, low, gap.size.x, gap.end.y - low)
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.tint = Color(0.12, 0.11, 0.1)
	by.ash = 0.0
	KitHamletBay.flat(by, frame, Rect2(gap.position, gap.size), -RECESS, 1.0, 0.0, Vector4.ONE * 0.2)
	var boards: int = maxi(roundi(area.size.x / 0.24), 3)
	var each: float = area.size.x / boards
	var gone: int = by.rng.randi() % (boards * 3)
	for index: int in boards:
		if index == gone:
			continue
		var x: float = area.position.x + (index + 0.5) * each
		_bar(
			work, frame, Vector2(x, low + 0.02 + by.rng.randf() * 0.05),
			Vector2(x, area.end.y - 0.02 - by.rng.randf() * 0.05), -RECESS + 0.03,
			Vector2(each * 0.93, 0.04), paint, by.rng.randf() < PAINTED
		)
	for share: float in ([0.18, 0.55, 0.86] if is_door else [0.2, 0.8]) as Array[float]:
		var y: float = lerpf(maxf(low, 0.0), area.end.y, share)
		_bar(
			work, frame, Vector2(area.position.x + 0.04, y), Vector2(area.end.x - 0.04, y),
			-RECESS + 0.07, Vector2(0.12, 0.05), paint * 0.86, true
		)


## A timber seen from one side only: a bar between two points of the wall's
## face, drawn and nothing else.
static func _bar(
	work: KitWork, frame: Transform3D, from: Vector2, to: Vector2, z: float, thick: Vector2,
	tint: Color, is_painted: bool = false
) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.TIMBER)
	by.tint = tint if is_painted else FRAME.lerp(Color.WHITE, 0.5)
	by.tint *= by.rng.randf_range(0.78, 1.0)
	var up: Vector2 = (to - from).normalized()
	var turn: Basis = frame.basis * Basis(
		Vector3(up.y, -up.x, 0.0), Vector3(up.x, up.y, 0.0), Vector3.BACK
	)
	var middle: Vector2 = (from + to) * 0.5
	var long: float = from.distance_to(to)
	by.box(
		frame * Vector3(middle.x, middle.y, z), Vector3(thick.x, long, thick.y), turn,
		KitMesh.Cut.SHARP, false, KitPhoto.board(by.rng, thick.x, long)
	)
