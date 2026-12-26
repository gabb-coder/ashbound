class_name KitLinesViaduct
extends RefCounted
## The quarry tramway's viaduct, a pier at a time: each has half an arch to
## either side of it, so that eight of them side by side fill a chunk to its
## very edge and none crosses it. Where an arch has fallen one pier has only
## the other half, or stands alone (KitLinesFallen).
##
## The line runs along x. `size.y` is the way from the ground to the deck.

const BAY: float = 8.0
const WIDE: float = 3.4
const MODULES: Dictionary[StringName, Vector3] = {
	&"viaduct_bay": Vector3(BAY, 10.0, WIDE), &"viaduct_end": Vector3(BAY, 10.0, WIDE),
	&"viaduct_abutment": Vector3(BAY, 6.0, WIDE), &"viaduct_wall": Vector3(BAY, 3.0, WIDE),
	&"plate_bay": Vector3(BAY, 4.0, 2.9),
}
const RAISED: Array[StringName] = []
## Whether a module has half an arch towards -x (x) and towards +x (y), for
## whoever draws it from far off.
const ARCHES: Dictionary[StringName, Vector2i] = {
	&"viaduct_bay": Vector2i(1, 1), &"viaduct_end": Vector2i(1, 0),
	&"viaduct_abutment": Vector2i(0, 1),
}
## Half as thick as a pier is, along the line, m.
const PIER: float = 0.85
## The arch is half a circle.
const RISE: float = BAY * 0.5 - PIER
## Masonry between the arch's highest point and the deck, m.
const CROWN: float = 0.65
## From the deck down to where the arch springs, m.
const SPRING: float = RISE + CROWN
## A course of its cut stones is so high, m.
const COURSE: float = 0.46
const PARAPET: Vector2 = Vector2(0.85, 0.36)
## How deep the arch's ring is that carries whoever is on it, m.
const DEEP: float = 0.5
## The solid part of half an arch: under these angles (degrees) it is cut into
## straight pieces.
const CUTS: PackedFloat32Array = [0.0, 25.0, 50.0, 72.0, 90.0]
## Where an arch has broken off each course ends in so many stones, each of
## them that much shorter or longer than the course and turned so far
## (radians); each of the lowest two has lost one.
const TORN_STONES: int = 3
const TORN_REACH: Vector2 = Vector2(0.8, 1.04)
const TORN_TURN: float = 0.05
const TORN_LOST: int = 2
## So far into the pier they reach, m.
const TORN_IN: float = 0.14


static func build(work: KitWork, module: StringName) -> void:
	match module:
		&"viaduct_bay":
			_pier(work)
			_half_arch(work, -1.0)
			_half_arch(work, 1.0)
		&"viaduct_end":
			_pier(work)
			_half_arch(work, -1.0)
			_torn(work)
		&"viaduct_abutment":
			block(work, -BAY * 0.5, PIER, work.size.y)
			_half_arch(work, 1.0)
			_parapets(work, -BAY * 0.5, 0.0)
		&"viaduct_wall":
			block(work, -BAY * 0.5, BAY * 0.5, work.size.y)
			_parapets(work, -BAY * 0.5, 0.0)
			_parapets(work, 0.0, BAY * 0.5)
		&"plate_bay": _plate_bay(work)


## The point on the underside of half an arch, `angle` (radians) up from where
## it springs, x out from the pier's middle.
static func under(angle: float, high: float, more: float = 0.0) -> Vector2:
	return Vector2(
		BAY * 0.5 - cos(angle) * (RISE + more), high - SPRING + sin(angle) * (RISE + more)
	)


## What `work` draws masonry with.
static func masonry(work: KitWork) -> KitMesh:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	by.tint = work.stone_tint * 0.92
	by.burn = work.burn * 0.12
	return by


## A block of masonry across the whole width, down into the ground.
static func block(work: KitWork, from: float, to: float, top: float, wide: float = WIDE) -> void:
	var middle: Vector3 = Vector3((from + to) * 0.5, (top - KitWork.FOUNDATION) * 0.5, 0.0)
	var measure: Vector3 = Vector3(to - from, top + KitWork.FOUNDATION, wide)
	work.solid(middle, measure, KitWork.STONE)
	if work.is_drawn:
		masonry(work).box(middle, measure)


static func _pier(work: KitWork) -> void:
	var high: float = work.size.y
	block(work, -PIER, PIER, high)
	# A foot that stands out a little, and the band the arches rest on.
	var foot: float = minf(high - SPRING, 1.0)
	KitCutStone.mass(
		work, Vector3(0.0, (foot - KitWork.FOUNDATION) * 0.5, 0.0),
		Vector3(PIER * 2.0 + 0.14, foot + KitWork.FOUNDATION, WIDE + 0.14), COURSE
	)
	KitCutStone.mass(
		work, Vector3(0.0, high - SPRING - 0.1, 0.0),
		Vector3(PIER * 2.0 + 0.08, 0.26, WIDE + 0.1), COURSE, false, true
	)


static func _half_arch(work: KitWork, side: float) -> void:
	var high: float = work.size.y
	for cut: int in CUTS.size() - 1:
		var a: Vector2 = under(deg_to_rad(CUTS[cut]), high)
		var b: Vector2 = under(deg_to_rad(CUTS[cut + 1]), high)
		var turn: Basis = Basis(Vector3.BACK, (b - a).angle())
		var out: Vector2 = (a - b).orthogonal().normalized()
		var middle: Vector2 = (a + b) * 0.5 - out * (DEEP * 0.5 - 0.03) * signf(-out.y)
		if side < 0.0:
			turn = Basis(Vector3.BACK, -(b - a).angle())
		if cut + 2 == CUTS.size():
			# Level: turned it would reach out of its bay.
			turn = Basis.IDENTITY
			middle = Vector2((a.x + b.x) * 0.5, (a.y + b.y + DEEP) * 0.5)
		work.solid(
			Vector3(middle.x * side, middle.y, 0.0),
			Vector3(b.x - a.x if turn == Basis.IDENTITY else a.distance_to(b), DEEP, WIDE),
			KitWork.STONE, turn
		)
		var over: float = b.y if cut + 2 < CUTS.size() else high - CROWN
		work.solid(
			Vector3((a.x + b.x) * 0.5 * side, (over + high) * 0.5, 0.0),
			Vector3(b.x - a.x, high - over, WIDE), KitWork.STONE
		)
	_parapets(work, minf(side * BAY * 0.5, 0.0), maxf(side * BAY * 0.5, 0.0))
	if work.is_drawn:
		KitLinesArch.half(work, side)


## Along both edges from `from` to `to`: whole, low or gone.
static func _parapets(work: KitWork, from: float, to: float) -> void:
	var high: float = work.size.y
	for face: float in [-1.0, 1.0]:
		var z: float = face * (WIDE - PARAPET.y) * 0.5
		var luck: float = work.rng.randf()
		KitCutStone.mass(
			work, Vector3((from + to) * 0.5, high - 0.1, face * WIDE * 0.5),
			Vector3(to - from, 0.24, 0.16), COURSE, false, true
		)
		if luck < 0.3:
			continue
		var end: float = to if luck > 0.5 else lerpf(from, to, 0.45)
		var measure: Vector3 = Vector3(end - from, PARAPET.x - 0.12, PARAPET.y)
		var middle: Vector3 = Vector3((from + end) * 0.5, high + measure.y * 0.5, z)
		work.solid(middle, measure, KitWork.STONE)
		if work.is_drawn:
			masonry(work).box(middle, measure)
		KitCutStone.mass(
			work, Vector3(middle.x, high + PARAPET.x - 0.05, z),
			Vector3(measure.x, 0.16, PARAPET.y + 0.1), COURSE, true, true
		)


## The side an arch has broken from: its springing still stands out, course
## under course, and stones hang in the edge.
static func _torn(work: KitWork) -> void:
	var high: float = work.size.y
	for course: int in 4:
		var y: float = high - SPRING + 0.3 + course * 0.62
		var out: float = [0.34, 0.62, 0.5, 0.2][course] + work.rng.randf_range(-0.08, 0.1)
		var middle: Vector3 = Vector3(PIER + out * 0.5, y, work.rng.randf_range(-0.2, 0.2))
		work.solid(middle, Vector3(out, 0.62, WIDE * 0.86), KitWork.STONE)
		if work.is_drawn:
			_torn_course(work, middle, Vector3(out, 0.62, WIDE * 0.86), course < TORN_LOST)
	_parapets(work, 0.0, PIER)


## The stones of one of its courses, side by side, let into the pier.
static func _torn_course(work: KitWork, middle: Vector3, measure: Vector3, is_low: bool) -> void:
	var by: KitMesh = work.mesh(SceneryMaterials.MASONRY)
	var lost: int = by.rng.randi() % TORN_STONES if is_low else -1
	var wide: float = measure.z / TORN_STONES
	for number: int in TORN_STONES:
		var out: float = measure.x * by.rng.randf_range(TORN_REACH.x, TORN_REACH.y)
		if number == lost:
			continue
		KitCutStone.colour(work, by)
		by.box(
			Vector3(
				PIER + out * 0.5 - TORN_IN * 0.5, middle.y,
				middle.z + (number - (TORN_STONES - 1) * 0.5) * wide
			),
			Vector3(out + TORN_IN, measure.y - KitCutStone.JOINT, wide - KitCutStone.JOINT * 2.0),
			Basis(Vector3.UP, by.rng.randf_range(-TORN_TURN, TORN_TURN)), KitMesh.Cut.HEWN, true,
			KitPhoto.stone(by.rng)
		)


## A low bridge of the same length: two plate girders on a stone pier, a deck
## of baulks between them.
static func _plate_bay(work: KitWork) -> void:
	var high: float = work.size.y
	var wide: float = work.size.z
	block(work, -0.5, 0.5, high - 0.6, wide)
	work.dressed(Vector3(0.0, high - 0.64, 0.0), Vector3(1.2, 0.2, wide + 0.14))
	for side: float in [-1.0, 1.0]:
		var z: float = side * (wide * 0.5 - 0.14)
		work.iron(
			Vector3(-BAY * 0.5, high - 0.27, z), Vector3(BAY * 0.5, high - 0.27, z), 0.54, 0.07,
			Vector3.UP
		)
		for edge: float in [-0.53, 0.0]:
			work.iron(
				Vector3(-BAY * 0.5, high + edge, z), Vector3(BAY * 0.5, high + edge, z), 0.05, 0.24,
				Vector3.UP
			)
		for rib: int in 7:
			var x: float = (rib - 3) * 1.2
			work.iron(
				Vector3(x, high - 0.52, z + side * 0.05), Vector3(x, high - 0.02, z + side * 0.05),
				0.06, 0.08
			)
	work.solid(
		Vector3(0.0, high - 0.1, 0.0), Vector3(BAY, 0.18, wide - 0.4), KitWork.WOOD
	)
	for baulk: int in 20:
		if work.rng.randf() < 0.08:
			continue
		var x: float = (baulk + 0.5) * BAY / 20.0 - BAY * 0.5
		work.beam(
			Vector3(x, high - 0.1, -wide * 0.5 + 0.2), Vector3(x, high - 0.1, wide * 0.5 - 0.2),
			0.34, 0.16, Vector3.RIGHT, Vector2(-1.0, -1.0), false
		)
