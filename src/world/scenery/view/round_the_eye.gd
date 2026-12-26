class_name RoundTheEye
extends RefCounted
## Something that is worked out square by square of the land and kept for every
## square round the eye: the nearest first, one square or less at a time, and
## let go of once it is far behind. What it is, `make` says.
##
## All positions are canonical, x and z.

## Side of a square, m.
var side: float
## How far from the eye it is kept, to the nearest point of a square, m. More
## than anyone asks for.
var reach: float
## Where the nearest point is between these two, m, squares come together with
## the others of a larger one with sides of `together`, m. 0: they do not.
var together: float = 0.0
var together_from: float = 0.0
var together_to: float = 0.0

## Takes a square's coordinates and returns what is kept of it, or null when it
## has only done a part of the work and wants to be asked again.
var _make: Callable
var _have: Dictionary[Vector2i, Variant] = {}
## Squares still to be made, the nearest first, and how far each is.
var _missing: Array[Vector2i] = []
var _away: PackedFloat32Array = []
var _next: int = 0
var _eye: Vector2 = Vector2.INF


func _init(square_side: float, make: Callable) -> void:
	side = square_side
	_make = make


## Does one small piece of the work for what lies within `within` m of `eye`.
## Returns whether there was any. As long as `within` is well below `reach` it
## looks at all the squares only once in a while.
func step(eye: Vector2, within: float) -> bool:
	if is_there(eye, within):
		return false
	# What is missing is in the order of how far it is from where it looked last:
	# after a leap that would be the wrong land first, and far too much of it.
	if not _has_looked(eye, within) or _eye.distance_to(eye) > side:
		_look_round(eye)
		return true
	var square: Vector2i = _missing[_next]
	var made: Variant = _make.call(square)
	if made != null:
		_have[square] = made
		_next += 1
	return true


## Whether everything within `within` m of `eye` is there and step() knows it.
func is_there(eye: Vector2, within: float) -> bool:
	if not _has_looked(eye, within):
		return false
	return _next >= _missing.size() or _away[_next] > within + _eye.distance_to(eye)


## Everything nearer to `eye` than this is there, m. Below 0 where nothing is.
func there_to(eye: Vector2) -> float:
	if not _eye.is_finite():
		return -INF
	var known_to: float = reach if _next >= _missing.size() else minf(reach, _away[_next])
	return known_to - _eye.distance_to(eye)


## What is kept of the squares with any point between `from` and `to` m of
## `eye`.
func between(eye: Vector2, from: float, to: float) -> Array:
	var found: Array = []
	var low: Vector2i = square_at(eye - Vector2.ONE * to)
	var high: Vector2i = square_at(eye + Vector2.ONE * to)
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			var square: Vector2i = Vector2i(x, z)
			if not _have.has(square):
				continue
			var area: Rect2 = area_of(square)
			if nearest(area, eye) <= to and furthest(area, eye) >= from:
				found.append(_have[square])
	return found


func count() -> int:
	return _have.size()


func forget() -> void:
	_have.clear()
	_missing.clear()
	_away.clear()
	_next = 0
	_eye = Vector2.INF


func square_at(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / side), floori(at.y / side))


func area_of(square: Vector2i) -> Rect2:
	return Rect2(Vector2(square) * side, Vector2.ONE * side)


## How far the nearest and the furthest point of `area` are from `eye`, m.
static func nearest(area: Rect2, eye: Vector2) -> float:
	return eye.distance_to(eye.clamp(area.position, area.end))


static func furthest(area: Rect2, eye: Vector2) -> float:
	var off: Vector2 = (eye - area.get_center()).abs() + area.size * 0.5
	return off.length()


## Whether the squares it knows to be missing are all there may be within
## `within` m of `eye`.
func _has_looked(eye: Vector2, within: float) -> bool:
	return _eye.is_finite() and _eye.distance_to(eye) + within <= reach


## As if so far away `square` is made: never further than it is.
func _turn_of(square: Vector2i, away: float, eye: Vector2) -> float:
	if together <= 0.0 or away <= together_from or away > together_to:
		return away
	var area: Rect2 = area_of(square)
	var low: Vector2i = Vector2i((area.position / together).floor())
	var high: Vector2i = Vector2i((area.end / together).ceil())
	var turn: float = away
	for x: int in range(low.x, high.x):
		for z: int in range(low.y, high.y):
			var larger: Rect2 = Rect2(Vector2(x, z) * together, Vector2.ONE * together)
			turn = minf(turn, nearest(larger, eye))
	return maxf(turn, together_from)


func _look_round(eye: Vector2) -> void:
	_eye = eye
	var missing: Array[Array] = []
	var low: Vector2i = square_at(eye - Vector2.ONE * reach)
	var high: Vector2i = square_at(eye + Vector2.ONE * reach)
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			var square: Vector2i = Vector2i(x, z)
			if _have.has(square):
				continue
			var away: float = nearest(area_of(square), eye)
			if away <= reach:
				missing.append([_turn_of(square, away, eye), square])
	missing.sort()
	_missing.clear()
	_away.clear()
	_next = 0
	for one: Array in missing:
		_away.append(one[0])
		_missing.append(one[1])
	# One more square all round stays, so that walking to and fro along a
	# border does not make the same ones over and over.
	for square: Vector2i in _have.keys():
		if nearest(area_of(square), eye) > reach + side:
			_have.erase(square)
