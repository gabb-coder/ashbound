class_name HeightJob
extends RefCounted
## Works out a square grid of ground heights a few rows at a time, so that the
## work can be spread over frames. The result is the same however it is cut
## up.

var _generator: TerrainGenerator
var _side: int
var _origin: Vector2
var _spacing: float
var _next_row: int = 0
var _heights: PackedFloat32Array = PackedFloat32Array()


## `side` samples each way, `spacing` m apart, the first at `origin`
## (canonical x and z).
func _init(generator: TerrainGenerator, side: int, origin: Vector2, spacing: float) -> void:
	_generator = generator
	_side = side
	_origin = origin
	_spacing = spacing
	_heights.resize(side * side)


## Works out up to `rows` more rows. Returns whether that was the last.
func step(rows: int) -> bool:
	var end_row: int = mini(_next_row + rows, _side)
	# Handed over whole: while this object held on to it too, every value
	# written would copy all of it.
	var heights: PackedFloat32Array = _heights
	_heights = PackedFloat32Array()
	_heights = _generator.fill_rows(heights, _side, _next_row, end_row, _origin, _spacing)
	_next_row = end_row
	return is_done()


## Works out all that is left.
func finish() -> void:
	step(_side)


func is_done() -> bool:
	return _next_row >= _side


## The heights, row by row along z. Whole once is_done().
func get_heights() -> PackedFloat32Array:
	return _heights
