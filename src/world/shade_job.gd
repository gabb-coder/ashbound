class_name ShadeJob
extends RefCounted
## Works out which parts of a tile keep the sun off anything, a few rows at a
## time. With a low sun every tile near by would else be drawn into each of the
## shadow maps, and that was more than half of all triangles; but level ground,
## and a slope that faces the sun, shades nothing.
##
## A ray from shaded ground up to the sun goes into the hill through a side
## that is turned away from the sun. So only those sides have to be there, seen
## from both faces (terrain_shade.gdshader), and all that lies in the light
## may be left out.

const SIDE: int = TerrainTile.SIDE
const BORDER: int = TerrainTile.BORDER
## Parts along each side of a tile, and squares along each side of a part.
const PARTS: int = 4
const QUADS: int = TerrainTile.QUADS / PARTS
const ALL: int = (1 << PARTS * PARTS) - 1
## Ground no further under the edge of a shadow than this counts as lit, m: so
## little is less than the shadow maps' own bias.
const LEAST_DEPTH: float = 0.05

## A bit for each part, row by row, that shades something. Whole once it is
## done.
var parts: int = 0

var _heights: PackedFloat32Array
## Whether the rows it goes through run along x, one after another along z.
var _along_x: bool
## From one row to the next away from the sun, in the list and in rows.
var _onward: int
## How far toward the sun a ray strays along a row between two rows, in steps
## of the grid, and how far it rises, m.
var _shift: float
var _rise: float
var _next: int = 1
## How high the edge of the shadow is over each point of the last row, m.
var _edge: PackedFloat32Array


## `heights` are those of a tile (TerrainTile.plan), `spacing` m apart, `to_sun`
## the way to the sun, which stands above the horizon.
func _init(heights: PackedFloat32Array, spacing: float, to_sun: Vector3) -> void:
	_heights = heights
	_along_x = absf(to_sun.z) >= absf(to_sun.x)
	var along: float = to_sun.z if _along_x else to_sun.x
	_onward = -1 if along > 0.0 else 1
	_shift = (to_sun.x if _along_x else to_sun.z) / absf(along)
	_rise = spacing * to_sun.y / absf(along)
	_edge.resize(SIDE)
	for at: int in SIDE:
		_edge[at] = _heights[_index(0, at)]


## Goes through up to `rows` more rows. Returns whether that was the last.
func step(rows: int) -> bool:
	var end: int = mini(_next + rows, SIDE)
	for row: int in range(_next, end):
		_go_on(row)
	_next = end
	return is_done()


func is_done() -> bool:
	return _next >= SIDE


func _go_on(row: int) -> void:
	var before: PackedFloat32Array = _edge
	var now: PackedFloat32Array = PackedFloat32Array()
	now.resize(SIDE)
	var start: int = _index(row, 0)
	var stride: int = 1 if _along_x else SIDE
	var back: int = _index(row - 1, 0)
	var whole: int = floori(_shift)
	var share: float = _shift - whole
	for at: int in SIDE:
		var here: float = _heights[start + at * stride]
		now[at] = here
		var low: int = at + whole
		if low < 0 or low + 1 >= SIDE:
			continue
		var edge: float = before[low] + (before[low + 1] - before[low]) * share - _rise
		if edge <= here:
			continue
		now[at] = edge
		if edge - here > LEAST_DEPTH:
			var toward: float = _heights[back + low * stride]
			toward += (_heights[back + (low + 1) * stride] - toward) * share
			# Turned away from the sun, not only shaded by something else.
			if toward - _rise > here:
				_mark(row, at)
	_edge = now


## The parts with the squares that lie before this point towards the sun: there
## the ground falls away from it.
func _mark(row: int, at: int) -> void:
	var line: int = (row - 1 if _onward > 0 else SIDE - 1 - row) - BORDER
	if line < 0 or line >= TerrainTile.QUADS:
		return
	for beside: int in range(at - BORDER - 1, at - BORDER + 1):
		if beside >= 0 and beside < TerrainTile.QUADS:
			var x: int = beside if _along_x else line
			var z: int = line if _along_x else beside
			parts |= 1 << ((z / QUADS) * PARTS + x / QUADS)


## Where the point `at` of row `row` is in the list of heights.
func _index(row: int, at: int) -> int:
	var line: int = row if _onward > 0 else SIDE - 1 - row
	return line * SIDE + at if _along_x else at * SIDE + line
