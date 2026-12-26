class_name SceneryCellJob
extends SceneryJob
## Fills one chunk of the open land, a small piece at a time. What was put
## down by hand comes first, then the place chance has given this square of the
## land and its field walls, then the belts, then what stands about, and last
## whatever it takes for nothing to be bare. Each keeps out of the way of all
## before it.

## Pieces of a place made solid in one step.
const PIECES_PER_STEP: int = 8
const TREES_PER_STEP: int = 5
const SEGMENTS_PER_STEP: int = 6
## A segment of wall stands this deep in the ground, m.
const WALL_SUNK: float = 0.05
## Between two trees of a belt there is at least this, m.
const BELT_APART: float = 0.4
## Sizes of what is left of a hedge.
const HEDGE_SIZES: Vector2i = Vector2i(2, 4)
const SALT: int = 4099

var _plan: SceneryPlan
var _coord: Vector2i
var _placing: SceneryPlacing
var _relief: SceneryRelief
## What is still to be done, the next first: each a call that does a small
## piece of it and returns whether that was the last.
var _work: Array[Callable] = []
## The square it is in and those round it, whose walls may come in here.
var _tracts: Array[SceneryTract] = []
## Whose calls those are: a call does not keep what it is a call of.
var _workers: Array[RefCounted] = []
## What there is of the kind that is being put down, and how far it is.
var _sites: Array[ScenerySite] = []
var _making: SitePieces
var _outbuilding: SceneryOutbuilding
var _line_pieces: Array[SceneryPiece] = []
var _segments: Array = []
var _segment_discs: PackedVector3Array = PackedVector3Array()
var _next: int = 0
var _draw: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(plan: SceneryPlan, coord: Vector2i) -> void:
	super(null)
	_plan = plan
	_coord = coord
	_placing = SceneryPlacing.new(plan, coord)
	_relief = SceneryRelief.new(plan.ground, coord)
	_draw.seed = hash([plan.ground.ground_seed, coord, SALT])
	_tracts = _tracts_round(plan.square_at(coord))
	_outbuilding = SceneryOutbuilding.new(_placing)
	_work = [
		plan.laid_out.step.bind(plan), _step_tracts, _put_fixed, _put_lines,
		_put_sites, _outbuilding.step, _put_walls, _put_belts, _relief.step,
	]
	for index: int in plan.fields.size():
		if not ScatterKit.DRAWN_ONLY.has(plan.fields[index].layer):
			_workers.append(SceneryStands.new(_placing, plan.fields[index], _relief, index))
	for is_upright: bool in [true, false]:
		_workers.append(SceneryFiller.new(_placing, _relief, is_upright))
	for worker: RefCounted in _workers:
		_work.append(Callable(worker, &"step"))


func step() -> bool:
	if is_done():
		return true
	if _work[0].call():
		_work.pop_front()
		_next = 0
	if not _work.is_empty():
		return false
	# Somebody else may have been faster.
	_cell = _plan.cell(_coord) if _plan.has_cell(_coord) else _plan.remember(_placing.cell)
	return true


func is_done() -> bool:
	return _cell != null


func _tracts_round(square: Vector2i) -> Array[SceneryTract]:
	var found: Array[SceneryTract] = []
	for x: int in [-1, 0, 1]:
		for z: int in [-1, 0, 1]:
			found.append(_plan.tract_of(square + Vector2i(x, z)))
	return found


func _step_tracts() -> bool:
	while _next < _tracts.size() and _tracts[_next].is_done():
		_next += 1
	if _next < _tracts.size():
		_tracts[_next].step(_plan)
	return _next >= _tracts.size()


## What there is here of the ropeways and tramways that come through, once
## those are laid.
func _put_lines() -> bool:
	var here: Rect2 = SceneryPlan.chunk_area(_coord)
	if _next == 0:
		if not _plan.lines.step(here):
			return false
		for line: SceneryLine in _plan.lines.lines_in(here):
			_line_pieces.append_array(line.pieces.get(_coord, []))
			for disc: Vector3 in line.taken:
				if here.grow(disc.z).has_point(Vector2(disc.x, disc.y)):
					_placing.take(Vector2(disc.x, disc.y), disc.z)
	for piece: SceneryPiece in _line_pieces.slice(_next, _next + PIECES_PER_STEP):
		piece.ground = _plan.ground.ground_height(piece.at.origin.x, piece.at.origin.z)
		_placing.add_pieces([piece], piece.ground)
		_placing.cell.lines.append(piece)
	_next += PIECES_PER_STEP
	return _next >= _line_pieces.size()


func _put_fixed() -> bool:
	var here: Rect2 = SceneryPlan.chunk_area(_coord)
	var touching: Array = _plan.laid_out.pieces_in(_coord)
	var some: Array = touching.slice(_next, _next + PIECES_PER_STEP)
	for piece: SceneryPiece in some:
		var at: Vector2 = Vector2(piece.at.origin.x, piece.at.origin.z)
		_placing.take(at, SceneryKit.radius(piece))
		_placing.add_pieces([piece], _plan.ground.ground_height(at.x, at.y))
		if here.has_point(at):
			_placing.cell.pieces.append(piece)
	_next += PIECES_PER_STEP
	if _next < touching.size():
		return false
	_find_sites()
	return true


func _find_sites() -> void:
	for site: ScenerySite in _plan.laid_out.fixed_sites:
		if site.coord == _coord:
			_sites.append(site)
	for each: SceneryTract in _plan.laid_out.ring + _tracts:
		if each.site != null and each.site.coord == _coord:
			_sites.append(each.site)
	for site: ScenerySite in _sites:
		_placing.take(Vector2(site.at.origin.x, site.at.origin.z), site.radius)
		_placing.cell.sites.append(site)


## Makes one place's pieces, and them solid in the steps after that.
func _put_sites() -> bool:
	if _sites.is_empty():
		return true
	var site: ScenerySite = _sites[0]
	if _making == null:
		_making = _plan.pieces.of(site)
	if not _making.is_done():
		_making.step()
		return false
	var some: Array[SceneryPiece] = []
	for piece: SceneryPiece in _making.pieces.slice(_next, _next + PIECES_PER_STEP):
		some.append(piece.moved(site.at))
	_placing.add_pieces(some, site.at.origin.y)
	_next += PIECES_PER_STEP
	if _next >= _making.pieces.size():
		_next = 0
		_making = null
		_sites.pop_front()
	return _sites.is_empty()


func _put_walls() -> bool:
	if _next == 0:
		_find_segments()
	for each: Array in _segments.slice(_next, _next + SEGMENTS_PER_STEP):
		_put_segment(each[0], each[1])
	_next += SEGMENTS_PER_STEP
	if _next < _segments.size():
		return false
	# Only now: one segment touches the next.
	for disc: Vector3 in _segment_discs:
		_placing.take(Vector2(disc.x, disc.y), disc.z)
	return true


func _find_segments() -> void:
	for tract: SceneryTract in _plan.laid_out.ring + _tracts:
		for wall: SceneryFieldWall in tract.walls:
			for index: int in wall.by_chunk.get(_coord, PackedInt32Array()):
				_segments.append([wall, index])


func _put_segment(wall: SceneryFieldWall, index: int) -> void:
	var from: Vector3 = wall.ends[index * 2]
	var to: Vector3 = wall.ends[index * 2 + 1]
	var middle: Vector3 = (from + to) * 0.5
	var at: Vector2 = Vector2(middle.x, middle.z)
	var figure: StringName = wall.figures[index]
	if wall.is_hedge:
		_put_in_hedge(figure, at, hash([wall.from_seed, index]))
		return
	var reach: float = ScatterStand.reach_of(figure, 1)
	if not _placing.holds(at, reach):
		figure = SceneryFieldWall.RUBBLE
	var top: float = ScatterStand.top_of(figure, 1)
	var what: int = SceneryClearing.SEEDED
	what |= SceneryClearing.SOLID if top > 0.0 else 0
	var height: float = ScatterKit.BODY[figure].y
	if (
		not _placing.is_free(at, reach, 0.0)
		or not _plan.clearing.allows(at, reach, middle.y, height, what)
		or _plan.clearing.is_on_way(at, reach + _plan.rules.way_half)
	):
		return
	var along: Vector3 = (to - from).normalized()
	var across: Vector3 = Vector3(-along.z, 0.0, along.x).normalized()
	var frame: Transform3D = Transform3D(
		Basis(along, across.cross(along), across), middle + Vector3.DOWN * WALL_SUNK
	)
	ScatterStand.add(_placing.cell, figure, 1, frame, ScatterStand.look(_draw))
	_segment_discs.append(Vector3(at.x, at.y, reach))
	if top - WALL_SUNK >= _plan.rules.least_height:
		_placing.tall.append(at)


## One of the plants that are left of a hedge. They stand so close that they
## ask only what was there before for room, like the lengths of a wall.
func _put_in_hedge(figure: StringName, at: Vector2, from_seed: int) -> void:
	_draw.seed = from_seed
	var size: int = _draw.randi_range(HEDGE_SIZES.x, HEDGE_SIZES.y)
	var turned: Vector2 = SceneryStands.turned_by(_draw.randf_range(-1.0, 1.0), figure, _plan)
	var reach: float = ScatterStand.reach_of(figure, size)
	at = _placing.nearest_inside(at, reach)
	var ground: float = _plan.ground.ground_height(at.x, at.y)
	var what: int = SceneryClearing.SEEDED | SceneryClearing.SOLID | SceneryClearing.UPRIGHT
	if (
		_placing.is_free(at, reach, 0.0)
		and _plan.clearing.allows(at, reach, ground, ScatterStand.top_of(figure, size), what)
	):
		_placing.put(figure, size, Vector3(at.x, ground, at.y), turned, _draw)
		_segment_discs.append(Vector3(at.x, at.y, reach))


func _put_belts() -> bool:
	var trees: Array = _plan.laid_out.trees_in(_coord)
	var what: int = SceneryClearing.SOLID | SceneryClearing.UPRIGHT
	for tree: Array in trees.slice(_next, _next + TREES_PER_STEP):
		var figure: StringName = tree[0]
		var size: int = tree[1]
		_draw.seed = tree[3]
		var turned: Vector2 = SceneryStands.turned_by(
			_draw.randf_range(-1.0, 1.0), figure, _plan
		)
		var at: Vector2 = _placing.nearest_inside(tree[2], ScatterStand.reach_of(figure, size))
		_placing.stand(figure, size, at, turned, BELT_APART, what, _draw)
	_next += TREES_PER_STEP
	return _next >= trees.size()
