class_name SceneryRelief
extends RefCounted
## How the land lies in and round one chunk, in broad strokes: how steep it is
## and which way, what is a hollow, what lies under a crag. For deciding what
## would stand there; where its foot stands is asked of the ground itself.
##
## Worked out a few rows at a time, for many ask for it.

## From one height to the next, m, and how many there are each way: the chunk
## and a rim of one round it.
const SPACING: float = 8.0
const SIDE: int = 11
## The same for the wide look round that tells a hollow from a shoulder.
const WIDE: float = 32.0
const WIDE_SIDE: int = 7
const WIDE_RIM: int = 2
const ROWS: int = SIDE + WIDE_SIDE
## Points of the chunk at which its hollows are known, each way.
const HOLLOWS: int = 3

const ROWS_PER_STEP: int = 6

var _ground: TerrainGenerator
var _corner: Vector2
var _heights: PackedFloat32Array = PackedFloat32Array()
var _wide: PackedFloat32Array = PackedFloat32Array()
var _hollows: PackedFloat32Array = PackedFloat32Array()
var _row: int = 0


func _init(ground: TerrainGenerator, coord: Vector2i) -> void:
	_ground = ground
	_corner = Vector2(coord * TerrainSettings.CHUNK_SIZE)


## Works out a few more rows. Returns whether those were the last.
func step() -> bool:
	for turn: int in ROWS_PER_STEP:
		if not is_done():
			_look_along_row()
	return is_done()


func _look_along_row() -> void:
	if _row < SIDE:
		var z: float = _corner.y + (_row - 1) * SPACING
		for column: int in SIDE:
			_heights.append(_ground.height_at(_corner.x + (column - 1) * SPACING, z))
	elif _row < ROWS:
		var z: float = _corner.y + (_row - SIDE - WIDE_RIM) * WIDE
		for column: int in WIDE_SIDE:
			_wide.append(_ground.height_at(_corner.x + (column - WIDE_RIM) * WIDE, z))
	_row += 1
	if _row == ROWS:
		_find_hollows()


func is_done() -> bool:
	return _row >= ROWS


## How the ground rises at (x, z) towards +x and +z, metres for each metre.
func rise(x: float, z: float) -> Vector2:
	var column: int = clampi(floori((x - _corner.x) / SPACING) + 1, 0, SIDE - 2)
	var row: int = clampi(floori((z - _corner.y) / SPACING) + 1, 0, SIDE - 2)
	var at: int = row * SIDE + column
	var north_west: float = _heights[at]
	var north_east: float = _heights[at + 1]
	var south_west: float = _heights[at + SIDE]
	var south_east: float = _heights[at + SIDE + 1]
	return Vector2(
		north_east - north_west + south_east - south_west,
		south_west - north_west + south_east - north_east,
	) / (2.0 * SPACING)


## How far (x, z), in the chunk, lies below the land 64 m round it, m;
## negative on a top.
func hollow(x: float, z: float) -> float:
	var column: float = clampf((x - _corner.x) / WIDE, 0.0, HOLLOWS - 1.001)
	var row: float = clampf((z - _corner.y) / WIDE, 0.0, HOLLOWS - 1.001)
	var at: int = floori(row) * HOLLOWS + floori(column)
	var across: float = column - floorf(column)
	return lerpf(
		lerpf(_hollows[at], _hollows[at + 1], across),
		lerpf(_hollows[at + HOLLOWS], _hollows[at + HOLLOWS + 1], across), row - floorf(row)
	)


func _find_hollows() -> void:
	for z: int in HOLLOWS:
		for x: int in HOLLOWS:
			var at: int = (z + WIDE_RIM) * WIDE_SIDE + x + WIDE_RIM
			var round_it: float = (
				_wide[at - WIDE_RIM] + _wide[at + WIDE_RIM]
				+ _wide[at - WIDE_RIM * WIDE_SIDE] + _wide[at + WIDE_RIM * WIDE_SIDE]
			)
			_hollows.append(round_it * 0.25 - _wide[at])
