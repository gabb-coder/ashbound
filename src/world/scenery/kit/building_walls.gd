class_name BuildingWalls
extends RefCounted
## The walls of a BuildingSpec as pieces of the kit: the stretches between its
## openings, what is over and under those, and its dressed stones.

## Longer stretches are cut in two or more, so that no two look the same, m.
const STRETCH: float = 6.0
## The top of a wall that falls does so in lengths of about this, m.
const STEP: float = 2.6
const LEAST: float = 0.25
const LINTEL: float = 0.34
const SILL: float = 0.13
## Wider openings have a beam of timber over them, not a stone, m.
const STONE_SPAN: float = 2.4
const QUOIN: float = 0.7
const RUBBLE: float = 0.28
## Walls lower than this at a corner have lost its dressed stones, m.
const LEAST_CORNER: float = 0.9


static func pieces(spec: BuildingSpec) -> Array[SceneryPiece]:
	var made: Array[SceneryPiece] = []
	for side: BuildingOpening.Wall in BuildingOpening.Wall.values():
		if maxf(top_at(spec, side, 0.0), top_at(spec, side, length(spec, side))) > 0.0:
			_side(spec, side, made)
	if spec.material == SceneryMaterials.MASONRY and spec.is_dressed:
		_corners(spec, made)
	return made


static func is_along_x(side: BuildingOpening.Wall) -> bool:
	return side == BuildingOpening.Wall.NORTH or side == BuildingOpening.Wall.SOUTH


static func length(spec: BuildingSpec, side: BuildingOpening.Wall) -> float:
	return spec.footprint.x if is_along_x(side) else spec.footprint.y


## The middle of the wall's foot `along` a side, x running along it. North is
## -z; both ends are counted from the west or the north.
static func frame(spec: BuildingSpec, side: BuildingOpening.Wall, along: float) -> Transform3D:
	var out: Vector2 = (spec.footprint - Vector2.ONE * spec.wall_thickness) * 0.5
	var at: float = along - length(spec, side) * 0.5
	match side:
		BuildingOpening.Wall.NORTH: return Transform3D(Basis.IDENTITY, Vector3(at, 0.0, -out.y))
		BuildingOpening.Wall.SOUTH: return Transform3D(Basis.IDENTITY, Vector3(at, 0.0, out.y))
		BuildingOpening.Wall.EAST: return Transform3D(
			Basis(Vector3.UP, -PI * 0.5), Vector3(out.x, 0.0, at)
		)
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-out.x, 0.0, at))


## How high the wall stands there, m.
static func top_at(spec: BuildingSpec, side: BuildingOpening.Wall, along: float) -> float:
	if spec.wall_tops.size() <= side:
		return spec.wall_height
	var tops: Vector2 = spec.wall_tops[side]
	return lerpf(tops.x, tops.y, along / length(spec, side))


static func _side(
	spec: BuildingSpec, side: BuildingOpening.Wall, made: Array[SceneryPiece]
) -> void:
	# The two that run along z stand between the other two.
	var inset: float = 0.0 if is_along_x(side) else spec.wall_thickness
	var last: float = length(spec, side) - inset
	var cuts: Array[BuildingOpening] = []
	for opening: BuildingOpening in spec.openings:
		if opening.side == side:
			cuts.append(opening)
	cuts.sort_custom(func(a: BuildingOpening, b: BuildingOpening) -> bool: return a.from < b.from)
	var at: float = inset
	var is_torn: bool = false
	for opening: BuildingOpening in cuts:
		var tears: bool = opening.state != BuildingOpening.State.WHOLE
		_stretch(spec, side, Vector2(at, opening.from), is_torn, tears, made)
		_opening(spec, opening, made)
		at = opening.to
		is_torn = tears
	_stretch(spec, side, Vector2(at, last), is_torn, false, made)


static func _stretch(
	spec: BuildingSpec, side: BuildingOpening.Wall, span: Vector2, torn_from: bool, torn_to: bool,
	made: Array[SceneryPiece]
) -> void:
	var long: float = span.y - span.x
	if long < LEAST:
		return
	var falls: bool = absf(top_at(spec, side, span.x) - top_at(spec, side, span.y)) > LEAST
	var count: int = ceili(long / (STEP if falls else STRETCH) - 0.01)
	for index: int in count:
		var from: float = span.x + long * index / count
		var to: float = span.x + long * (index + 1) / count
		var top: float = top_at(spec, side, (from + to) * 0.5)
		_length(
			spec, frame(spec, side, (from + to) * 0.5), Vector2(to - from, top),
			torn_from and index == 0, torn_to and index == count - 1, made
		)


## One length of wall, `measure` long and high.
static func _length(
	spec: BuildingSpec, where: Transform3D, measure: Vector2, torn_from: bool, torn_to: bool,
	made: Array[SceneryPiece]
) -> void:
	if measure.y < KitWork.SOLID_FROM:
		_rubble(spec, where, measure.x, made)
		return
	var size: Vector3 = Vector3(measure.x, measure.y, spec.wall_thickness)
	var module: StringName = &"wall"
	var turned: Transform3D = where
	if spec.material != SceneryMaterials.MASONRY:
		module = &"board_wall" if spec.material == SceneryMaterials.TIMBER else &"sheet_wall"
		# Its posts are inside.
		if where.basis.z.dot(where.origin) < 0.0:
			turned = where * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	elif torn_from and torn_to:
		module = &"wall_stump"
	elif torn_from or torn_to:
		module = &"wall_ragged"
		if torn_from:
			turned = where * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	elif measure.y < spec.wall_height - LEAST:
		module = &"wall_broken"
	made.append(spec.piece(module, turned, size, made.size()))


static func _opening(
	spec: BuildingSpec, opening: BuildingOpening, made: Array[SceneryPiece]
) -> void:
	var wide: float = opening.to - opening.from
	var where: Transform3D = frame(spec, opening.side, (opening.from + opening.to) * 0.5)
	var is_whole: bool = opening.state == BuildingOpening.State.WHOLE
	if opening.sill >= KitWork.SOLID_FROM:
		_length(
			spec, where, Vector2(wide, opening.sill - (SILL if is_whole else 0.0)), not is_whole,
			not is_whole, made
		)
	elif not is_whole:
		_rubble(spec, where, wide, made)
	if not is_whole or spec.material != SceneryMaterials.MASONRY:
		return
	if opening.sill >= KitWork.SOLID_FROM:
		var size: Vector3 = Vector3(wide - 0.02, SILL, spec.wall_thickness + 0.1)
		made.append(spec.piece(&"sill", _up(where, opening.sill - SILL), size, made.size()))
		if posmod(spec.from_seed + made.size(), 2) == 0:
			var frame_size: Vector3 = Vector3(wide, opening.head - opening.sill, 0.12)
			made.append(spec.piece(&"window", _up(where, opening.sill), frame_size, made.size()))
	var top: float = top_at(spec, opening.side, (opening.from + opening.to) * 0.5)
	_jambs(spec, opening, minf(opening.head, top), made)
	if top - opening.head < LEAST:
		return
	var is_stone: bool = wide <= STONE_SPAN and spec.is_dressed
	var high: float = minf(LINTEL, top - opening.head)
	made.append(
		spec.piece(
			&"lintel" if is_stone else &"beam_up", _up(where, opening.head),
			Vector3(wide + 0.5, high, spec.wall_thickness + 0.02), made.size()
		)
	)
	if top - opening.head - high > 0.12:
		made.append(
			spec.piece(
				&"wall_over", _up(where, opening.head + high),
				Vector3(wide, top - opening.head - high, spec.wall_thickness), made.size()
			)
		)


static func _jambs(
	spec: BuildingSpec, opening: BuildingOpening, head: float, made: Array[SceneryPiece]
) -> void:
	if not spec.is_dressed:
		return
	var foot: float = opening.sill if opening.sill >= KitWork.SOLID_FROM else 0.0
	if head - foot < LEAST:
		return
	var size: Vector3 = Vector3(0.4, head - foot, spec.wall_thickness)
	var about: Transform3D = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	made.append(
		spec.piece(&"jamb", _up(frame(spec, opening.side, opening.from), foot), size, made.size())
	)
	made.append(
		spec.piece(
			&"jamb", _up(frame(spec, opening.side, opening.to), foot) * about, size, made.size()
		)
	)


## What came down, on both sides of where it stood.
static func _rubble(
	spec: BuildingSpec, where: Transform3D, wide: float, made: Array[SceneryPiece]
) -> void:
	var size: Vector3 = Vector3(wide * 0.96, RUBBLE, 1.7)
	made.append(spec.piece(&"rubble", where, size, made.size()))


static func _up(where: Transform3D, high: float) -> Transform3D:
	return where.translated(Vector3.UP * high)


## Long and short stones up each corner that still stands.
static func _corners(spec: BuildingSpec, made: Array[SceneryPiece]) -> void:
	var half: Vector2 = spec.footprint * 0.5
	# From the south-east one on, each a quarter turn to the left of the last.
	var sides: Array[Vector2i] = [
		Vector2i(
			BuildingOpening.Wall.SOUTH, BuildingOpening.Wall.EAST
		), Vector2i(BuildingOpening.Wall.NORTH, BuildingOpening.Wall.EAST),
		Vector2i(
			BuildingOpening.Wall.NORTH, BuildingOpening.Wall.WEST
		), Vector2i(BuildingOpening.Wall.SOUTH, BuildingOpening.Wall.WEST),
	]
	for corner: int in sides.size():
		var is_east: bool = corner < 2
		var is_south: bool = corner == 0 or corner == 3
		var on_x: float = spec.footprint.x if is_east else 0.0
		var on_z: float = spec.footprint.y if is_south else 0.0
		var high: float = minf(
			top_at(spec, sides[corner].x, on_x), top_at(spec, sides[corner].y, on_z)
		)
		if high < LEAST_CORNER or _is_open(
			spec, sides[corner].x, on_x
		) or _is_open(spec, sides[corner].y, on_z):
			continue
		var at: Vector3 = Vector3(
			half.x if is_east else -half.x, 0.0, half.y if is_south else -half.y
		)
		made.append(
			spec.piece(
				&"quoins", Transform3D(Basis(Vector3.UP, PI * 0.5 * corner), at),
				Vector3(QUOIN, high - 0.12, QUOIN), made.size()
			)
		)


static func _is_open(spec: BuildingSpec, side: BuildingOpening.Wall, along: float) -> bool:
	for opening: BuildingOpening in spec.openings:
		if opening.side == side and along > opening.from - QUOIN and along < opening.to + QUOIN:
			return true
	return false
