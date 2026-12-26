class_name KitLinesArch
extends RefCounted
## The drawn half of a viaduct's arch: its spandrels, the ring of wedge stones
## on either face and the vault between them, stone by stone. The vault is
## round to the light, however few pieces it is of; its joints are what is
## seen of the mortar behind it.

## Wedge stones of half an arch.
const STONES: int = 10
## The spandrels' masonry comes down behind the ring in fewer pieces.
const PIECES: int = 6
## How high a wedge stone is and how far it stands out of the wall, m.
const DEEP: Vector2 = Vector2(0.4, 0.52)
const PROUD: float = 0.06
## How far a ring stone goes in under the arch, m.
const BITES: Vector2 = Vector2(0.5, 1.0)
## Half of a joint, and how far the mortar lies behind the stones, m.
const JOINT: float = 0.008
const MORTAR_IN: float = 0.018
## How far over the vault the spandrels end, m: behind the ring, and no light
## comes through its joints under them.
const SPANDREL_UP: float = 0.045
## How much light gets to the end of a bay in the step to the next.
const IN_THE_STEP: float = 0.55


static func half(work: KitWork, side: float) -> void:
	_spandrels(work, side)
	var wide: float = KitLinesViaduct.WIDE * 0.5 + PROUD
	var by: KitMesh = work.mesh(KitWork.DRESSED)
	for stone: int in STONES:
		var from: float = PI * 0.5 * stone / STONES
		var to: float = PI * 0.5 * (stone + 1) / STONES
		by.tint = work.stone_tint * KitCutStone.MORTAR
		by.burn = 0.0
		_vault(work, by, side, Vector2(from, to), Vector2(-wide + 0.02, wide - 0.02), MORTAR_IN)
		var gap: float = JOINT / KitLinesViaduct.RISE
		var angles: Vector2 = Vector2(from + gap, to - gap)
		var ends: Vector2 = Vector2.ZERO
		for face: int in 2:
			var out: float = face * 2.0 - 1.0
			KitCutStone.colour(work, by)
			var deep: float = by.rng.randf_range(DEEP.x, DEEP.y)
			var bite: float = by.rng.randf_range(BITES.x, BITES.y) - 0.25 * ((stone + face) % 2)
			ends[face] = out * (wide - bite)
			_front(work, by, side, angles, out, wide, deep)
			_vault(
				work, by, side, angles,
				Vector2(ends[face], out * wide) if out > 0.0 else Vector2(out * wide, ends[face])
			)
		# What is left between the two is one long stone or two.
		var cut: float = lerpf(ends.x, ends.y, by.rng.randf_range(0.35, 0.65))
		for part: Vector2 in [Vector2(ends.x, cut), Vector2(cut, ends.y)]:
			KitCutStone.colour(work, by)
			_vault(work, by, side, angles, part + Vector2(JOINT * 2.0, 0.0))
	_end(work, by, side, wide)


## The face of the arch where the next bay meets it, from the vault to the deck.
## The deck rises or falls by some centimetres from one bay to the next
## (SceneryViaduct.STEP): without it one would see the sky through that step.
static func _end(work: KitWork, by: KitMesh, side: float, wide: float) -> void:
	var x: float = KitLinesViaduct.BAY * 0.5 * side
	var high: float = work.size.y
	var low: float = KitLinesViaduct.under(PI * 0.5, high).y
	# As wide as the ring below, and no wider than the spandrels over it.
	var foot: float = wide * side
	var head: float = KitLinesViaduct.WIDE * 0.5 * side
	var first: int = by.corner_count()
	KitCutStone.colour(work, by)
	by.tint *= IN_THE_STEP
	by.quad(
		Vector3(x, high, head), Vector3(x, high, -head), Vector3(x, low, -foot),
		Vector3(x, low, foot), Vector2(by.rng.randf(), by.rng.randf()) * 1.5
	)
	# No more light than the vault gets where it is seen from under that.
	by.face(first, func(at: Vector3) -> Vector3:
		return Vector3.DOWN if at.y < high else Vector3(side, 0.0, 0.0)
	)


## A piece of the underside between two angles, from z to z, `behind` it by so
## much.
static func _vault(
	work: KitWork, by: KitMesh, side: float, angles: Vector2, across: Vector2, behind: float = 0.0
) -> void:
	var high: float = work.size.y
	var a: Vector2 = KitLinesViaduct.under(angles.x, high, behind)
	var b: Vector2 = KitLinesViaduct.under(angles.y, high, behind)
	var points: PackedVector3Array = [
		Vector3(b.x * side, b.y, across.x), Vector3(b.x * side, b.y, across.y),
		Vector3(a.x * side, a.y, across.y), Vector3(a.x * side, a.y, across.x),
	]
	if side > 0.0:
		points = [points[1], points[0], points[3], points[2]]
	var first: int = by.corner_count()
	by.quad(
		points[0], points[1], points[2], points[3], Vector2(by.rng.randf(), by.rng.randf()) * 1.5
	)
	var middle: Vector3 = Vector3(
		KitLinesViaduct.BAY * 0.5 * side, high - KitLinesViaduct.SPRING, 0.0
	)
	by.face(first, func(at: Vector3) -> Vector3:
		return ((middle - at) * Vector3(1.0, 1.0, 0.0)).normalized()
	)


## A wedge stone's face on one side of the viaduct, and its upper edge, which
## stands out of the wall over it.
static func _front(
	work: KitWork, by: KitMesh, side: float, angles: Vector2, out: float, wide: float, deep: float
) -> void:
	var high: float = work.size.y
	var row: Array[Vector2] = [
		KitLinesViaduct.under(angles.x, high, deep), KitLinesViaduct.under(angles.y, high, deep),
		KitLinesViaduct.under(angles.y, high), KitLinesViaduct.under(angles.x, high),
	]
	var points: PackedVector3Array = PackedVector3Array()
	for at: Vector2 in row:
		points.append(Vector3(at.x * side, at.y, out * wide))
	var uv: Vector2 = Vector2(by.rng.randf(), by.rng.randf()) * 1.5
	var inward: Vector3 = Vector3(0.0, 0.0, out * -(PROUD + 0.01))
	var edge: PackedVector3Array = [
		points[0] + inward, points[1] + inward, points[1], points[0],
	]
	if side * out < 0.0:
		points = [points[1], points[0], points[3], points[2]]
		edge = [edge[1], edge[0], edge[3], edge[2]]
	by.quad(points[0], points[1], points[2], points[3], uv)
	by.quad(edge[0], edge[1], edge[2], edge[3], uv)


## The masonry over the arch on both faces, and the deck.
static func _spandrels(work: KitWork, side: float) -> void:
	const PIER: float = KitLinesViaduct.PIER
	const BAY: float = KitLinesViaduct.BAY
	const WIDE: float = KitLinesViaduct.WIDE
	var high: float = work.size.y
	var by: KitMesh = KitLinesViaduct.masonry(work)
	for step: int in PIECES:
		var a: Vector2 = KitLinesViaduct.under(PI * 0.5 * step / PIECES, high, SPANDREL_UP)
		var b: Vector2 = KitLinesViaduct.under(PI * 0.5 * (step + 1) / PIECES, high, SPANDREL_UP)
		for face: float in [-1.0, 1.0]:
			var z: float = face * WIDE * 0.5
			var row: Array[Vector3] = [
				Vector3(a.x * side, high, z), Vector3(b.x * side, high, z),
				Vector3(b.x * side, b.y, z), Vector3(a.x * side, a.y, z),
			]
			if side * face < 0.0:
				row = [row[1], row[0], row[3], row[2]]
			by.quad(row[0], row[1], row[2], row[3], Vector2(a.x if side * face > 0.0 else -b.x, 0.0))
	# The deck is flagged: it is the back of the vault's stones.
	var flags: KitMesh = work.mesh(KitWork.DRESSED)
	KitCutStone.colour(work, flags)
	flags.quad(
		Vector3(minf(side * PIER, side * BAY * 0.5), high, -WIDE * 0.5),
		Vector3(maxf(side * PIER, side * BAY * 0.5), high, -WIDE * 0.5),
		Vector3(maxf(side * PIER, side * BAY * 0.5), high, WIDE * 0.5),
		Vector3(minf(side * PIER, side * BAY * 0.5), high, WIDE * 0.5)
	)
