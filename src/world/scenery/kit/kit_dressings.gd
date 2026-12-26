class_name KitDressings
extends RefCounted
## What a mason dresses a wall with: the stones of its corners and openings,
## and the piers of a gate.

const MODULES: Dictionary[StringName, Vector3] = {
	&"quoins": Vector3(0.7, 2.4, 0.7), &"jamb": Vector3(0.4, 2.1, 0.6),
	&"pier": Vector3(1.4, 4.8, 1.4), &"pier_broken": Vector3(1.4, 2.6, 1.4),
	&"lintel": Vector3(2.4, 0.36, 0.6), &"sill": Vector3(1.8, 0.14, 0.7),
	&"arch": Vector3(2.0, 2.2, 0.7),
}
const RAISED: Array[StringName] = [&"lintel", &"sill"]
## Dressed stones let into a wall that is itself solid.
const TRIM: Array[StringName] = [&"quoins", &"jamb"]
## How high a corner stone is, how far a short one goes along the wall, and how
## much of its length the shortest has beside the longest.
const QUOIN: Vector2 = Vector2(0.26, 0.52)
const SHORT: float = 0.34
const RAGGED: float = 0.74
## How far they stand out of the wall, m: hardly, for they are a part of it.
const OUT: Vector2 = Vector2(0.008, 0.024)
## A corner stone does so at the corner itself. Along either wall its face runs
## back until its end lies this deep in the wall, m: ends that stood out would
## throw a shadow each, in a sun along the wall, as long as the stone is high.
const RUNS_IN: float = 0.004


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"quoins": _quoins(work)
		&"jamb": _jamb(work)
		&"pier", &"pier_broken": _pier(work, module == &"pier_broken")
		&"lintel", &"sill": _slab(work, module == &"sill")
		&"arch": arch(work, Vector3.ZERO, work.size)


## Wedge-shaped stones round an opening `measure` wide and high, half round at
## the top; `at`: the middle of its foot. The jambs go down to the ground.
static func arch(work: KitWork, at: Vector3, measure: Vector3) -> void:
	var half: float = measure.x * 0.5
	var spring: float = measure.y - half
	var ring: float = 0.3
	for side: float in [-1.0, 1.0]:
		work.solid(
			at + Vector3(side * (half + ring * 0.5), spring * 0.5, 0.0),
			Vector3(ring, spring, measure.z), KitWork.STONE
		)
		var y: float = 0.0
		while y < spring - 0.05:
			var tall: float = minf(work.rng.randf_range(0.26, 0.38), spring - y)
			work.dressed(
				at + Vector3(side * (half + ring * 0.5), y + tall * 0.5, 0.0),
				Vector3(ring, tall - 0.015, measure.z), Basis.IDENTITY, false
			)
			y += tall
	var stones: int = 9
	for index: int in stones:
		var angle: float = PI * (index + 0.5) / stones
		var turn: Basis = Basis(Vector3.BACK, angle)
		var middle: Vector3 = at + Vector3(0.0, spring, 0.0) + turn.x * (half + ring * 0.5)
		work.dressed(
			middle,
			Vector3(
				ring * (1.15 if index == stones / 2 else 1.0), PI * (half + ring) / stones - 0.02,
				measure.z
			),
			turn, true, true
		)


## Long and short stones up a corner of a building: the corner itself is at x
## and z 0 of the module, the walls run toward -x and -z. No two are of a size,
## but none reaches further along a wall than the module is long that way: an
## opening may begin there.
static func _quoins(work: KitWork) -> void:
	var y: float = 0.0
	var is_long: bool = work.shape % 2 == 0
	var short: Vector2 = Vector2(minf(work.size.x, SHORT), minf(work.size.z, SHORT))
	while y < work.size.y - 0.02:
		var tall: float = work.rng.randf_range(QUOIN.x, QUOIN.y)
		if work.size.y - y - tall < QUOIN.x:
			tall = work.size.y - y
		var long: Vector2 = Vector2(work.size.x, short.y) if is_long else Vector2(short.x, work.size.z)
		long *= Vector2(work.rng.randf_range(RAGGED, 1.0), work.rng.randf_range(RAGGED, 1.0))
		_corner_stone(work, long, work.rng.randf_range(OUT.x, OUT.y), Vector2(y, y + tall - 0.012))
		is_long = not is_long
		y += tall


## A stone `long` along either wall, `out` of both at the corner and level with
## them at its ends, from `up.x` to `up.y`. What of it lies in the walls is cut
## off straight from one end to the other.
static func _corner_stone(work: KitWork, long: Vector2, out: float, up: Vector2) -> void:
	var middle: Vector3 = Vector3(out - long.x * 0.5, (up.x + up.y) * 0.5, out - long.y * 0.5)
	work.reach(middle, Vector3(long.x, up.y - up.x, long.y))
	if not work.is_drawn:
		return
	var by: KitMesh = work.mesh(KitWork.DRESSED)
	var first: int = by.corner_count()
	KitCutStone.colour(work, by)
	var uv: Vector2 = Vector2(by.rng.randf(), by.rng.randf()) * 3.0
	# Clockwise from above: the end on the wall along x, the corner, the other end.
	var plan: PackedVector2Array = [
		Vector2(out - long.x, -RUNS_IN), Vector2(out, out), Vector2(-RUNS_IN, out - long.y),
	]
	var high: PackedVector3Array = PackedVector3Array()
	var low: PackedVector3Array = PackedVector3Array()
	for at: Vector2 in plan:
		high.append(Vector3(at.x, up.y, at.y))
		low.append(Vector3(at.x, up.x, at.y))
	by.quad(high[0], high[1], low[1], low[0], uv)
	by.quad(high[1], high[2], low[2], low[1], uv + Vector2(long.x, 0.0))
	by.quad(high[2], high[0], low[0], low[2], uv)
	by.quad(high[2], high[1], high[0], high[0], uv)
	by.quad(low[0], low[1], low[2], low[2], uv)
	KitCutStone.stand_in_wet(work, by, first, up.x)


## The dressed stones up one side of an opening, which lies toward +x.
static func _jamb(work: KitWork) -> void:
	var y: float = 0.0
	var is_long: bool = work.shape % 2 == 0
	while y < work.size.y - 0.02:
		var tall: float = work.rng.randf_range(QUOIN.x, QUOIN.y)
		if work.size.y - y - tall < QUOIN.x:
			tall = work.size.y - y
		var long: float = work.size.x * (1.0 if is_long else 0.6) * work.rng.randf_range(RAGGED, 1.0)
		var out: float = work.rng.randf_range(OUT.x, OUT.y)
		work.dressed(
			Vector3(OUT.x - long * 0.5, y + tall * 0.5, 0.0),
			Vector3(long, tall - 0.012, work.size.z + out * 2.0), Basis.IDENTITY, false
		)
		is_long = not is_long
		y += tall


## A gate pier: dressed blocks on a plinth, a cap on it; or broken off.
static func _pier(work: KitWork, is_broken: bool) -> void:
	var high: float = work.size.y
	var wide: Vector2 = Vector2(work.size.x, work.size.z)
	work.dressed(
		Vector3(0.0, (0.45 - KitWork.FOUNDATION) * 0.5, 0.0),
		Vector3(wide.x + 0.14, 0.45 + KitWork.FOUNDATION, wide.y + 0.14), Basis.IDENTITY, false
	)
	work.solid(
		Vector3(0.0, (high - KitWork.FOUNDATION) * 0.5, 0.0),
		Vector3(wide.x, high + KitWork.FOUNDATION, wide.y), KitWork.STONE
	)
	if work.is_drawn:
		# What the joints open on.
		var core: KitMesh = work.mesh(KitWork.DRESSED)
		core.tint = work.stone_tint * 0.2
		core.burn = 0.0
		core.box(
			Vector3(0.0, (high - 0.7) * 0.5, 0.0), Vector3(wide.x - 0.1, high - 0.7, wide.y - 0.1)
		)
	var y: float = 0.45
	var most: float = high - (0.0 if is_broken else 0.62)
	while y < most - 0.02:
		var tall: float = minf(work.rng.randf_range(0.44, 0.62), most - y)
		var turn: Basis = Basis(Vector3.UP, work.rng.randf_range(-0.012, 0.012))
		# Each course is two stones, the joint now one way and now the other.
		var is_along: bool = work.rng.randf() < 0.5
		var share: float = work.rng.randf_range(0.36, 0.64)
		for half: int in 2:
			var part: float = share if half == 0 else 1.0 - share
			var off: float = (-0.5 + part * 0.5) if half == 0 else (0.5 - part * 0.5)
			var measure: Vector3 = Vector3(
				wide.x * part, tall, wide.y
			) if is_along else Vector3(wide.x, tall, wide.y * part)
			var is_gone: bool = is_broken and y + tall > most - 0.05 and half == 1
			if not is_gone:
				work.dressed(
					Vector3(
						wide.x * off if is_along else 0.0, y + tall * 0.5,
						0.0 if is_along else wide.y * off
					),
					measure - Vector3.ONE * 0.012, turn, false
				)
		y += tall
	if is_broken:
		return
	work.dressed(
		Vector3(0.0, high - 0.5, 0.0), Vector3(wide.x + 0.2, 0.24, wide.y + 0.2), Basis.IDENTITY,
		false, true
	)
	work.dressed(
		Vector3(0.0, high - 0.24, 0.0), Vector3(wide.x + 0.06, 0.28, wide.y + 0.06), Basis.IDENTITY,
		false
	)
	work.dressed(
		Vector3(0.0, high - 0.07, 0.0), Vector3(wide.x * 0.6, 0.18, wide.y * 0.6), Basis.IDENTITY,
		false
	)


## A long stone over an opening, or a worn one under it.
static func _slab(work: KitWork, is_sill: bool) -> void:
	work.dressed(
		Vector3(0.0, work.size.y * 0.5, 0.0), work.size - Vector3.ONE * 0.01, Basis.IDENTITY, true,
		true
	)
	if is_sill or not work.is_drawn:
		return
	# A crack right through some of them.
	if work.shape % 3 == 0:
		var by: KitMesh = work.mesh(KitWork.DRESSED)
		by.tint = Color(0.06, 0.06, 0.06)
		by.box(
			Vector3(work.size.x * 0.13, work.size.y * 0.5, 0.0),
			Vector3(0.012, work.size.y + 0.002, work.size.z + 0.002), Basis(Vector3.BACK, 0.3),
			KitMesh.Cut.SHARP, true
		)
