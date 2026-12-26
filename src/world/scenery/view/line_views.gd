class_name LineViews
extends Node3D
## The ropeways and tramways of the open land beyond where their pieces are
## drawn in full (PlaceViews does that, chunk by chunk), out to where nobody
## can make them out, and their ropes. Asks the plan's lines themselves, never
## the plan of a chunk: a line is known long before the woods beside it.

## Side of the squares it asks for, m.
const SIDE: float = 128.0
const ROPES: StringName = &"ropes"

var _settings: SceneryViewSettings
var _lines: LineViewSettings
var _in_browser: bool
var _plan: SceneryPlan
var _lists: RoundTheEye
var _ropes: RopeView = RopeView.new()
var _made_at: Vector2 = Vector2.INF
## The ropes nearer to there than this are drawn, m.
var _whole_to: float = -INF
## The pieces of the square in hand, and what has been made of them.
var _square: Vector2i
var _pieces: Array[SceneryPiece] = []
var _found: Dictionary[StringName, PackedFloat32Array] = {}
var _is_at_work: bool = false


func _init(settings: SceneryViewSettings, in_browser: bool) -> void:
	_settings = settings
	_lines = settings.lines
	_in_browser = in_browser
	_lists = RoundTheEye.new(SIDE, _make)
	add_child(_ropes)


## Another world, or the first. The rings let go of the lists.
func start_over(plan: SceneryPlan) -> void:
	_plan = plan
	_made_at = Vector2.INF
	_whole_to = -INF
	_is_at_work = false
	_ropes.take([])


## Hands `rings` what it draws by the hundred.
func add_to(rings: ScatterRings) -> void:
	var to: float = _lines.web_far_to if _in_browser else _lines.far_to
	var near_to: float = maxf(
		_settings.near_reach(true, _in_browser) - _lines.chunk_overlap, 0.0
	)
	var blocks: ArrayMesh = LineBlocks.block_mesh()
	_add(rings, blocks, LineBlocks.NEARER, Vector2(near_to, _lines.stout_from), 0.0)
	_add(rings, blocks, LineBlocks.FURTHER, Vector2(_lines.stout_from, to), _lines.shrink)
	_add(rings, LineBlocks.arch_mesh(), LineBlocks.ARCH, Vector2(near_to, to), _lines.shrink)


## Draws the ropes round `eye` anew if it has come far enough, or some are
## missing nearer than `within` m. Returns whether there was anything to do.
func step(eye: Vector2, within: float = INF) -> bool:
	if _is_drawn(eye, within, _lines.ropes_every):
		return false
	if _lists.step(eye, _reach(within)):
		return true
	var all: Array[HangingRope] = []
	for square: Dictionary in _lists.between(eye, 0.0, _reach(INF)):
		all.append_array(square[ROPES])
	_ropes.take(all)
	_made_at = eye
	_whole_to = _lists.there_to(eye)
	return true


func is_ready(eye: Vector2, within: float = INF) -> bool:
	return _is_drawn(eye, within, _lines.ropes_every * 2.0)


func _is_drawn(eye: Vector2, within: float, walked: float) -> bool:
	return (
		_made_at.distance_to(eye) < walked
		and _whole_to >= _reach(within) - ScatterRing.NEARLY
	)


## How far ropes have to be known for whoever sees `within` m, m.
func _reach(within: float) -> float:
	return minf(within, _lines.ropes_to) + _lines.ropes_every


func ropes() -> RopeView:
	return _ropes


func _add(
	rings: ScatterRings, mesh: ArrayMesh, figure: StringName, between: Vector2, shrink: float
) -> void:
	var ring: ScatterRing = ScatterRing.new(
		mesh, FarLook.material(), between, shrink, LineBlocks.LARGEST, false, false, _settings
	)
	ring.lists = _lists
	ring.figures = [figure]
	rings.add_ring(ring)


## Does a small piece of the work for one square; null until it is all done.
func _make(square: Vector2i) -> Variant:
	var area: Rect2 = Rect2(Vector2(square) * SIDE, Vector2.ONE * SIDE)
	if not _is_at_work or _square != square:
		if _plan.lines == null:
			return {ROPES: []}
		if not _plan.lines.step(area):
			return null
		_square = square
		_is_at_work = true
		_found = LineBlocks.empty()
		_pieces = _pieces_in(square, area)
	for index: int in mini(_lines.pieces_a_step, _pieces.size()):
		LineBlocks.add(_pieces.pop_back(), _found)
	if not _pieces.is_empty():
		return null
	_is_at_work = false
	var made: Dictionary = {ROPES: _ropes_in(area)}
	for figure: StringName in _found:
		if not _found[figure].is_empty():
			made[figure] = ScatterTile.new(_found[figure], area)
	return made


func _pieces_in(square: Vector2i, area: Rect2) -> Array[SceneryPiece]:
	var found: Array[SceneryPiece] = []
	var chunks: int = roundi(SIDE / TerrainSettings.CHUNK_SIZE)
	for line: SceneryLine in _plan.lines.lines_in(area):
		for x: int in chunks:
			for z: int in chunks:
				found.append_array(line.pieces.get(square * chunks + Vector2i(x, z), []))
	return found


## A rope is in the square it begins in.
func _ropes_in(area: Rect2) -> Array[HangingRope]:
	var found: Array[HangingRope] = []
	for line: SceneryLine in _plan.lines.lines_in(area):
		for rope: HangingRope in line.ropes:
			if area.has_point(Vector2(rope.from.x, rope.from.z)):
				found.append(rope)
	return found
