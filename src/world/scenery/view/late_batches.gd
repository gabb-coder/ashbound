class_name LateBatches
extends RefCounted
## What of a ScatterRing came after the world was shown. All that stood there
## when the darkness lifted stands; a square of the land that comes later, where
## the ring should have been drawn already, does not appear from one frame to
## the next: with the others that came in the same gathering it is a batch that
## grows up out of the ground. The shaders know an instance's batch by its number
## (ScatterTile.BATCH), 0 for what has nothing to grow, and grown() of each.
##
## Knows nothing of what it is for. Squares are told by their corner.

## As many can grow at once as a vec4 has room for. With all of them growing
## what comes then simply stands there.
const MOST: int = 4

var _rise: float
## How far each batch has grown, 0 to 1.
var _grown: PackedFloat32Array = [1.0, 1.0, 1.0, 1.0]
## The squares that are drawn, and those being gathered, each with its batch.
var _drawn: Dictionary[Vector2, int] = {}
var _next: Dictionary[Vector2, int] = {}
## The batch of what is new in this gathering, and whether anything is.
var _new: int = 0
var _has_new: bool = false


## `rise_seconds`: how long a batch grows.
func _init(rise_seconds: float) -> void:
	_rise = rise_seconds


## A gathering begins.
func begin() -> void:
	_next = {}
	_has_new = false
	_new = _grown.find(1.0) + 1


## The number for what stands in `square`. `is_wanted`: it should have been seen
## already, if it was not there before.
func number_of(square: Vector2, is_wanted: bool) -> int:
	if _next.has(square):
		return _next[square]
	var number: int = _drawn.get(square, 0)
	if number > 0 and _grown[number - 1] >= 1.0:
		number = 0
	if is_wanted and not _drawn.has(square):
		number = _new
		_has_new = _has_new or number > 0
	_next[square] = number
	return number


## What was gathered is drawn from now on.
func change_over() -> void:
	_drawn = _next
	_next = {}
	if _has_new:
		_grown[_new - 1] = 0.0
	_has_new = false


## Goes on for `delta` s, or to the end if nobody sees it (`is_hidden`).
## Returns whether that changed anything.
func step(delta: float, is_hidden: bool) -> bool:
	if is_whole():
		return false
	for index: int in MOST:
		_grown[index] = 1.0 if is_hidden else minf(_grown[index] + delta / _rise, 1.0)
	return true


func is_whole() -> bool:
	return _grown.count(1.0) == MOST


## The share of its height each batch has, as the shaders want it.
func grown() -> Vector4:
	var share: Vector4 = Vector4.ONE
	for index: int in MOST:
		share[index] = smoothstep(0.0, 1.0, _grown[index]) if _grown[index] < 1.0 else 1.0
	return share


## Nothing is drawn any more.
func forget() -> void:
	_drawn = {}
	_next = {}
	_has_new = false
	_grown.fill(1.0)
