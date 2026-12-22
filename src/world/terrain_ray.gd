class_name TerrainRay
extends RefCounted
## Follows a straight line over the ground of a TerrainGenerator to where it
## first goes down into it. The ground is flat triangles between its heights
## at whole metres, so within each of them the crossing is worked out
## exactly, not searched for. High above the ground the line is followed in
## long strides: however steeply the ground rises, it cannot reach the line
## within one.

## The corners of a square metre are at most this far from a point in it, m.
const SQUARE_REACH: float = 1.4142136
## A stride shorter than this is not worth taking: going on square by square
## is cheaper, m.
const SHORTEST_STRIDE: float = 3.0

var _ground: TerrainGenerator
var _from: Vector3
var _way: Vector3
## How much closer the line and the ground can come over its whole length, m.
var _closing: float
## How far the ground can rise within a square metre, m.
var _rise: float
## SHORTEST_STRIDE as a share of the line.
var _worth: float = INF

## How far along the line it has been followed, 0 to 1.
var _at: float = 0.0
## Whether the line was above the ground there.
var _above: bool = false
## The square metre the line is in, by its lowest corner, and the height of
## the ground at each corner: north is towards -Z, east towards +X.
var _x: int = 0
var _z: int = 0
var _nw: float = 0.0
var _ne: float = 0.0
var _sw: float = 0.0
var _se: float = 0.0


## Where the line from `from` to `to` (canonical) first goes from above the
## ground of `ground` to below it, or INF.
static func cast(ground: TerrainGenerator, from: Vector3, to: Vector3) -> Vector3:
	return TerrainRay.new(ground, from, to)._first_crossing()


func _init(ground: TerrainGenerator, from: Vector3, to: Vector3) -> void:
	_ground = ground
	_from = from
	_way = to - from
	var across: float = sqrt(_way.x * _way.x + _way.z * _way.z)
	_closing = ground.settings.steepest_rise * across - _way.y
	_rise = ground.settings.steepest_rise * SQUARE_REACH
	if across > 0.0:
		_worth = SHORTEST_STRIDE / across


func _first_crossing() -> Vector3:
	_stride()
	if _at >= 1.0:
		return Vector3.INF
	_enter_square()
	while true:
		var out_x: float = INF
		var out_z: float = INF
		if _way.x != 0.0:
			out_x = ((_x + 1 if _way.x > 0.0 else _x) - _from.x) / _way.x
		if _way.z != 0.0:
			out_z = ((_z + 1 if _way.z > 0.0 else _z) - _from.z) / _way.z
		var out: float = clampf(minf(out_x, out_z), _at, 1.0)
		var top: float = maxf(maxf(_nw, _ne), maxf(_sw, _se))
		var clear: float = _from.y + _way.y * out - top
		if clear > 0.0 and _from.y + _way.y * _at > top:
			_above = true
		else:
			var met: float = _crossing(out)
			if met <= 1.0:
				return _from + _way * met
		_at = out
		if _at >= 1.0:
			return Vector3.INF
		if clear > _closing * _worth + _rise:
			_stride()
			if _at >= 1.0:
				return Vector3.INF
		if _at > out:
			_enter_square()
		else:
			_next_square(out_x <= out_z)
	return Vector3.INF


## Goes on along the line for as long as it is well clear of the ground, to
## where it has to be followed square by square, or to its end.
func _stride() -> void:
	while _at < 1.0:
		var here: Vector3 = _from + _way * _at
		var clear: float = here.y - _ground.height_at(here.x, here.z) - _rise
		if clear <= 0.0 or clear < _closing * _worth:
			return
		_above = true
		_at = _at + clear / _closing if _closing > 0.0 else 1.0


## Looks up the square metre the line is in.
func _enter_square() -> void:
	_x = floori(_from.x + _way.x * _at)
	_z = floori(_from.z + _way.z * _at)
	_nw = _ground.height_at(_x, _z)
	_ne = _ground.height_at(_x + 1, _z)
	_sw = _ground.height_at(_x, _z + 1)
	_se = _ground.height_at(_x + 1, _z + 1)


## Goes on to the next square: along X when `along_x`, otherwise along Z.
func _next_square(along_x: bool) -> void:
	if along_x and _way.x > 0.0:
		_x += 1
		_nw = _ne
		_sw = _se
		_ne = _ground.height_at(_x + 1, _z)
		_se = _ground.height_at(_x + 1, _z + 1)
	elif along_x:
		_x -= 1
		_ne = _nw
		_se = _sw
		_nw = _ground.height_at(_x, _z)
		_sw = _ground.height_at(_x, _z + 1)
	elif _way.z > 0.0:
		_z += 1
		_nw = _sw
		_ne = _se
		_sw = _ground.height_at(_x, _z + 1)
		_se = _ground.height_at(_x + 1, _z + 1)
	else:
		_z -= 1
		_sw = _nw
		_se = _ne
		_nw = _ground.height_at(_x, _z)
		_ne = _ground.height_at(_x + 1, _z)


## Where the line goes down into the ground between here and `out`, where it
## leaves the square; INF when it does not. The ground is flat to each side
## of the square's diagonal.
func _crossing(out: float) -> float:
	var at: float = _at
	var gap: float = _gap_at(at)
	if _above and gap < 0.0:
		# It came to the very edge of the square from above.
		gap = 0.0
	var towards_diagonal: float = _way.x + _way.z
	if towards_diagonal != 0.0:
		var diagonal: float = (_x + _z + 1 - _from.x - _from.z) / towards_diagonal
		if diagonal > at and diagonal < out:
			var there: float = _gap_at(diagonal)
			if gap >= 0.0 and there <= 0.0 and gap > there:
				return lerpf(at, diagonal, gap / (gap - there))
			at = diagonal
			gap = there
	var leaving: float = _gap_at(out)
	if gap >= 0.0 and leaving <= 0.0 and gap > leaving:
		return lerpf(at, out, gap / (gap - leaving))
	_above = leaving >= 0.0
	return INF


## How far the line is above the ground of this square at `at`, m.
func _gap_at(at: float) -> float:
	var u: float = _from.x + _way.x * at - _x
	var v: float = _from.z + _way.z * at - _z
	var ground: float = 0.0
	if u + v <= 1.0:
		ground = _nw + (_ne - _nw) * u + (_sw - _nw) * v
	else:
		ground = _se + (_sw - _se) * (1.0 - u) + (_ne - _se) * (1.0 - v)
	return _from.y + _way.y * at - ground
