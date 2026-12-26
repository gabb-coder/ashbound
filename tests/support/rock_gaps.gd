class_name RockGaps
extends RefCounted
## Finds the clefts in a heap of rocks that somebody can fall into and not get
## out of: places wide enough to stand in, between two upright faces that are
## across from each other and closer than NARROW. Looks at level cuts through
## all that is solid.

## How far apart the cuts and the points in them are, m.
const LEVEL: float = 0.25
const CELL: float = 0.1
## A little less than half a player's width, m.
const BODY: float = 0.36
## A cleft is narrower than this, m, counted in whole cells, which makes one of
## 0.9 m up to so wide; and it goes up by so many cuts.
const NARROW: float = 1.05
const DEEP: int = 2
## In a corner that opens faster than this one slides along and out: how much
## wider the space gets for every metre along it, at 60 degrees.
const OPENS: float = 1.15
const WAYS: int = 8
## How far along a cleft its width is looked at again, cells.
const ALONG: float = 2.0
const NEXT_TO: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var _half: int = 0
var _wide: int = 0
## Where there is rock in each cut, and where nobody can stand for it.
var _cuts: Array[PackedByteArray] = []
var _blocked: Array[PackedByteArray] = []


## Every place in a cleft between `solids`, up to `out` from the middle and
## from the height `low` to `high`.
func find(
	solids: Array[ScenerySolid], out: float, low: float, high: float
) -> PackedVector3Array:
	_half = ceili(out / CELL)
	_wide = _half * 2 + 1
	_cuts.clear()
	_blocked.clear()
	var count: int = ceili((high - low) / LEVEL) + 1
	for number: int in count:
		_cuts.append(_cut(solids, low + number * LEVEL))
		_blocked.append(_round(_cuts[number]))
	var found: PackedVector3Array = PackedVector3Array()
	for number: int in count - DEEP:
		for at: int in _wide * _wide:
			if _blocked[number][at] == 1 and _cuts[number][at] == 0:
				for way: Vector2i in NEXT_TO:
					var next: Vector2i = Vector2i(at % _wide, at / _wide) + way
					if _is_cleft(number, next):
						found.append(
							Vector3(next.x - _half, 0.0, next.y - _half) * CELL
							+ Vector3.UP * (low + number * LEVEL)
						)
	return found


func _cut(solids: Array[ScenerySolid], level: float) -> PackedByteArray:
	var cut: PackedByteArray = PackedByteArray()
	cut.resize(_wide * _wide)
	for solid: ScenerySolid in solids:
		var bounds: AABB = solid.at * AABB(-solid.half, solid.half * 2.0)
		if level < bounds.position.y or level > bounds.end.y:
			continue
		var into: Transform3D = solid.at.affine_inverse()
		var step: Vector3 = into.basis.x * CELL
		var half: Vector3 = solid.half
		var from: Vector3 = (bounds.position / CELL).floor().clampf(-_half, _half)
		var to: Vector3 = (bounds.end / CELL).ceil().clampf(-_half, _half)
		for z: int in range(int(from.z), int(to.z) + 1):
			var at: Vector3 = into * Vector3(from.x * CELL, level, z * CELL)
			for x: int in range(int(from.x), int(to.x) + 1):
				if absf(at.x) <= half.x and absf(at.y) <= half.y and absf(at.z) <= half.z:
					cut[(z + _half) * _wide + x + _half] = 1
				at += step
	return cut


## The rock and all that is less than BODY away from it.
func _round(cut: PackedByteArray) -> PackedByteArray:
	var blocked: PackedByteArray = cut.duplicate()
	var reach: int = ceili(BODY / CELL)
	for z: int in range(reach, _wide - reach):
		for x: int in range(reach, _wide - reach):
			var at: int = z * _wide + x
			if cut[at] == 0 or cut[at - 1] + cut[at + 1] + cut[at - _wide] + cut[at + _wide] == 4:
				continue
			for down: int in range(-reach, reach + 1):
				for right: int in range(-reach, reach + 1):
					if Vector2(right, down).length() * CELL <= BODY:
						blocked[at + down * _wide + right] = 1
	return blocked


## Whether one can stand there, and between two walls that go up from there by
## DEEP cuts.
func _is_cleft(number: int, spot: Vector2i) -> bool:
	if spot.x < 0 or spot.y < 0 or spot.x >= _wide or spot.y >= _wide:
		return false
	for level: int in DEEP + 1:
		if _blocked[number + level][spot.y * _wide + spot.x] == 1:
			return false
	for way: int in WAYS:
		var across: Vector2 = Vector2.RIGHT.rotated(PI * way / WAYS)
		if _width(number, spot, across) > NARROW:
			continue
		var along: Vector2 = across.orthogonal() * ALONG
		var before: float = _width(number, Vector2(spot) - along, across)
		var after: float = _width(number, Vector2(spot) + along, across)
		if absf(after - before) < OPENS * ALONG * 2.0 * CELL and minf(before, after) > 0.0:
			return true
	return false


## The width of the free space round a point (in cells) in the direction
## `across`, m, in the wider of the two cuts; 0 in the rock.
func _width(number: int, at: Vector2, across: Vector2) -> float:
	var widest: float = 0.0
	for level: int in [0, DEEP]:
		var cut: PackedByteArray = _cuts[number + level]
		if _is_rock(cut, at):
			return 0.0
		var width: float = 0.0
		for side: float in [-1.0, 1.0]:
			var steps: int = 1
			while steps * CELL <= NARROW and not _is_rock(cut, at + across * side * steps):
				steps += 1
			width += steps * CELL
		widest = maxf(widest, width)
	return widest


func _is_rock(cut: PackedByteArray, at: Vector2) -> bool:
	var x: int = roundi(at.x)
	var z: int = roundi(at.y)
	return x >= 0 and z >= 0 and x < _wide and z < _wide and cut[z * _wide + x] == 1
