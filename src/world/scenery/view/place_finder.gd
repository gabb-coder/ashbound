class_name PlaceFinder
extends RefCounted
## Finds the places of the open land for PlaceViews, a little at a time and the
## nearest first, and makes the pieces of each.
##
## Four sorts of thing are places here: those of the squares
## (SceneryPlan.sites_within), the small ones between them, which only the
## plan of a chunk tells, what was put down by hand in a chunk, and what a
## chunk has of the ropeways and tramways.

const CHUNK: float = TerrainSettings.CHUNK_SIZE
## Two places nearer to each other than this are one that was told twice, m.
const SAME_WITHIN: float = 0.5
## A square is kept one side beyond its reach (RoundTheEye), and a place in it
## may be a diagonal further off than its nearest point.
const SQUARES_KEPT: float = 1.0 + sqrt(2.0)

var _settings: SceneryViewSettings
var _in_browser: bool
var _plan: SceneryPlan
## Does a piece of the work of planning a chunk; returns whether it is done.
var _plan_chunk: Callable
## Is given every place that is found: its pieces, the frame those are in,
## whether somebody else draws it from afar, and how many times as many
## triangles as usual it may have there.
var _take: Callable
## Whether the place of that key has been taken and not been let go of.
var _is_known: Callable
## The squares and the chunks that have been asked for their places.
var _squares: RoundTheEye
var _chunks: RoundTheEye
var _fixed: FixedChunks


func _init(
	settings: SceneryViewSettings, in_browser: bool, plan_chunk: Callable, take: Callable,
	is_known: Callable
) -> void:
	_settings = settings
	_in_browser = in_browser
	_plan_chunk = plan_chunk
	_take = take
	_is_known = is_known


## Another world, or the first.
func start_over(plan: SceneryPlan) -> void:
	_plan = plan
	var chunks: int = plan.rules.square_chunks if plan.rules != null else 1
	_squares = RoundTheEye.new(chunks * CHUNK, _find_in_square)
	_squares.reach = _settings.far_to + _settings.find_ahead + _settings.search_every
	# Those further off are not seen before all of their FarPlaces.SIDE are there.
	_squares.together = FarPlaces.SIDE
	_squares.together_from = (
		_settings.by_square_from() + _settings.find_ahead + _settings.search_every
	)
	_squares.together_to = _settings.far_to + _settings.find_ahead
	_chunks = RoundTheEye.new(CHUNK, _find_small)
	_chunks.reach = _small_to() + _settings.search_every
	_fixed = FixedChunks.new(plan.layout)


## The eye has come to `eye`, canonical x and z.
func look_round(eye: Vector2) -> void:
	_fixed.look_round(eye, _squares.reach, _squares.reach + _squares.side)


## Each does one small piece of the work for what is nearer to `eye` than
## `within` m, and returns whether there was any.
func step_small(eye: Vector2, within: float) -> bool:
	return _chunks.step(eye, minf(within, _small_to()))


func step_large(eye: Vector2, within: float) -> bool:
	return _squares.step(eye, minf(within, _settings.far_to) + _settings.find_ahead)


## What was put down by hand in a chunk is one place.
func step_fixed(within: float) -> bool:
	if _fixed.is_done(within):
		return false
	if _plan_chunk.call(_fixed.next()):
		var pieces: Array[SceneryPiece] = _plan.cell(_fixed.next()).pieces
		_fixed.take_next()
		if not pieces.is_empty():
			_take_fixed(pieces, false)
	return true


## Whether all of them nearer to `eye` than `within` m have been found.
func is_done(eye: Vector2, within: float) -> bool:
	return (
		_squares.is_there(eye, minf(within, _settings.far_to) + _settings.find_ahead)
		and _chunks.is_there(eye, minf(within, _small_to())) and _fixed.is_done(within)
	)


## The same for those that show from afar.
func is_large_known(eye: Vector2, within: float) -> bool:
	return _squares.is_there(eye, within) and _fixed.is_done(within)


## Whether all of them are that lie in a square of FarPlaces whose nearest point
## is `away` m from `eye`.
func is_square_known(eye: Vector2, away: float) -> bool:
	return is_large_known(eye, clampf(away, _squares.together_from, _settings.far_to))


## Beyond this a place is forgotten, m: far enough that the square it was
## found in is forgotten too, or it would not be found again.
func keep_to(is_small: bool) -> float:
	var found_in: RoundTheEye = _chunks if is_small else _squares
	return found_in.reach + found_in.side * SQUARES_KEPT


## By what a place that is told twice is known to be the same.
static func key_of(at: Transform3D) -> Vector3i:
	return Vector3i((at.origin / SAME_WITHIN).round())


## Small places are looked for as far as this, m.
func _small_to() -> float:
	return (
		_settings.near_reach(true, _in_browser) + _settings.join_ahead + _settings.find_ahead
	)


func _find_in_square(square: Vector2i) -> Variant:
	var area: Rect2 = _squares.area_of(square)
	if not PlaceBlocks.are_sites_known(_plan, area):
		return null
	for site: ScenerySite in PlaceBlocks.sites_in(_plan, area):
		if PlaceBlocks.is_small(site) or _is_known.call(key_of(site.at)):
			continue
		var making: SitePieces = _plan.pieces.of(site)
		if not making.step():
			return null
		_take.call(making.pieces, site.at, false, SceneryRecipes.far_share(site.kind))
	return true


func _find_small(coord: Vector2i) -> Variant:
	if not _plan_chunk.call(coord):
		return null
	for site: ScenerySite in _plan.cell(coord).sites:
		if _is_known.call(key_of(site.at)):
			continue
		var making: SitePieces = _plan.pieces.of(site)
		if not making.step():
			return null
		_take.call(making.pieces, site.at, PlaceBlocks.is_small(site), 1.0)
	_take_fixed(_plan.cell(coord).lines, true)
	return true


## `small`: somebody else (LineViews) draws them from afar.
func _take_fixed(pieces: Array[SceneryPiece], small: bool) -> void:
	if pieces.is_empty():
		return
	var middle: Vector3 = Vector3.ZERO
	for piece: SceneryPiece in pieces:
		middle += piece.at.origin / pieces.size()
	var to_own: Transform3D = Transform3D(Basis.IDENTITY, -middle)
	var own: Array[SceneryPiece] = []
	for piece: SceneryPiece in pieces:
		own.append(piece.moved(to_own))
	_take.call(own, Transform3D(Basis.IDENTITY, middle), small, 1.0)
