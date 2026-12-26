class_name ScatterFloor
extends RefCounted
## The ground of one chunk for all that is only drawn there: its height at
## every whole metre, exactly the triangles people walk on, how the land lies,
## and which squares nothing has to be kept out of. Every plant asks for all of
## that, and the ground itself works its answer out anew each time: known once
## for a chunk's thousand plants, all of them together cost a few of them.
##
## Worked out a few rows at a time. Those of the last chunks are kept: a chunk
## is strewn layer by layer, and not all layers at once.

const SIDE: int = TerrainSettings.CHUNK_SIZE + 1
const ROWS_PER_STEP: int = 6
## Side of a square that is looked at for what has to stay free, m, and how
## many of them there are along the chunk.
const SQUARE: float = ScatterJob.SQUARE
const SQUARES: int = ScatterJob.SQUARES
const SQUARES_PER_STEP: int = 16
## So many chunks are kept.
const KEPT: int = 48

## How the land lies, in broad strokes; null on the pad.
var relief: SceneryRelief
var heights: PackedFloat32Array = PackedFloat32Array()
## For each square of the chunk, row by row: 1 where nothing that is only drawn
## could be in the way of anything.
var is_open: PackedByteArray = PackedByteArray()

var _plan_id: int
var _ground: TerrainGenerator
var _clearing: SceneryClearing
var _corner: Vector2
## How far from its foot anything may still matter to what has to stay free, m.
var _margin: float
var _row: int = 0

static var _kept: Dictionary[Vector2i, ScatterFloor] = {}


## That of chunk `coord`: the same one for every layer.
static func of(plan: SceneryPlan, coord: Vector2i) -> ScatterFloor:
	var known: ScatterFloor = _kept.get(coord)
	if known != null and known._plan_id == plan.get_instance_id():
		return known
	_kept.erase(coord)
	if _kept.size() >= KEPT:
		_kept.erase(_kept.keys()[0])
	_kept[coord] = ScatterFloor.new(plan, coord)
	return _kept[coord]


func _init(plan: SceneryPlan, coord: Vector2i) -> void:
	_plan_id = plan.get_instance_id()
	_ground = plan.ground
	_clearing = plan.clearing
	_corner = Vector2(coord * TerrainSettings.CHUNK_SIZE)
	for rule: SceneryScatterRule in plan.rules.scatter:
		if not ScatterKit.DRAWN_ONLY.has(ScatterKit.layer_of(rule.figures[0])):
			continue
		_margin = maxf(_margin, plan.rules.way_half + rule.off_way)
		for figure: StringName in rule.figures:
			_margin = maxf(_margin, ScatterKit.radius(figure, ScatterKit.SIZES))
	if plan.ground.settings.is_pad(coord):
		_row = SIDE
		return
	relief = SceneryRelief.new(plan.ground, coord)
	heights.resize(SIDE * SIDE)


## Does one small piece of the work. Returns whether that was the last.
func step() -> bool:
	if relief != null and not relief.is_done():
		relief.step()
	elif _row < SIDE:
		var until: int = mini(_row + ROWS_PER_STEP, SIDE)
		var filling: PackedFloat32Array = heights
		# Let go of first, or every value written copies all of them.
		heights = PackedFloat32Array()
		heights = _ground.fill_rows(filling, SIDE, _row, until, _corner, 1.0)
		_row = until
	elif is_open.size() < SQUARES * SQUARES:
		_look_at_squares()
	return is_done()


func is_done() -> bool:
	return is_open.size() == SQUARES * SQUARES


## Where (x, z), canonical, stands on the ground: the direction that is up
## there, and in w its height, m. The chunk is taken to be level on the pad.
func under(x: float, z: float) -> Vector4:
	if relief == null:
		return Vector4(0.0, 1.0, 0.0, 0.0)
	var column: float = clampf(x - _corner.x, 0.0, SIDE - 1.001)
	var row: float = clampf(z - _corner.y, 0.0, SIDE - 1.001)
	var at: int = int(row) * SIDE + int(column)
	var u: float = column - int(column)
	var v: float = row - int(row)
	var north_east: float = heights[at + 1]
	var south_west: float = heights[at + SIDE]
	var up: Vector3
	var height: float
	if u + v <= 1.0:
		var north_west: float = heights[at]
		up = Vector3(north_west - north_east, 1.0, north_west - south_west).normalized()
		height = north_west + (north_east - north_west) * u + (south_west - north_west) * v
	else:
		var south_east: float = heights[at + SIDE + 1]
		up = Vector3(south_west - south_east, 1.0, north_east - south_east).normalized()
		height = (
			south_east + (south_west - south_east) * (1.0 - u)
			+ (north_east - south_east) * (1.0 - v)
		)
	return Vector4(up.x, up.y, up.z, height)


## How high the ground is at `at`, in the chunk or beside it, m.
func height_at(at: Vector2) -> float:
	var off: Vector2 = at - _corner
	if off.x < 0.0 or off.y < 0.0 or off.x >= SIDE - 1 or off.y >= SIDE - 1:
		return _ground.ground_height(at.x, at.y)
	return under(at.x, at.y).w


## Whether nothing has to be kept out of the square `at` is in.
func is_open_at(at: Vector2) -> bool:
	var square: Vector2i = Vector2i((at - _corner) / SQUARE).clampi(0, SQUARES - 1)
	return is_open[square.y * SQUARES + square.x] == 1


func _look_at_squares() -> void:
	var reach: float = SQUARE * sqrt(0.5) + _margin
	for turn: int in mini(SQUARES_PER_STEP, SQUARES * SQUARES - is_open.size()):
		var index: int = is_open.size()
		var middle: Vector2 = Vector2(index % SQUARES, index / SQUARES) + Vector2.ONE * 0.5
		is_open.append(1 if _clearing.is_open(_corner + middle * SQUARE, reach) else 0)
