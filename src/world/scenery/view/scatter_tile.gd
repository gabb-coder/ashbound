class_name ScatterTile
extends RefCounted
## All instances of one figure of the scatter in one square of the land, put
## in order so that those of any part of the square can be had without looking
## at each: a detailed figure is drawn only close by, and must not be submitted
## for the whole square. Of what thins out toward the end of its reach
## (scenery_plants.gdshader) those that end last come first in each part, so
## that the ones that have ended already are not handed out at all.

## Parts along each side.
const PARTS: int = 4
const EACH: int = ScatterKit.FLOATS_EACH
## Where in an instance its x, y and z are, and the number of its own.
const X: int = 3
const Y: int = 7
const Z: int = 11
const OWN_NUMBER: int = 17
## The number of what came with it (LateBatches).
const BATCH: int = 18
## An instance is put in order as one number: its part, how early it ends, and
## its place in what was given.
const PART_SHIFT: int = 48
const OWN_SHIFT: int = 32
const OWN_STEPS: int = 65535

var area: Rect2
var floats: PackedFloat32Array = PackedFloat32Array()
## The lowest and the highest foot, m.
var low: float = INF
var high: float = -INF

## Where in `floats` each part begins, and where the last one ends.
var _starts: PackedInt32Array = PackedInt32Array()


## `given`: instances as SceneryPlan.scatter() hands them out, all in
## `in_area`. Of those only `share` is kept, always the same ones.
func _init(given: PackedFloat32Array, in_area: Rect2, share: float = 1.0) -> void:
	area = in_area
	var scale: float = PARTS / area.size.x
	var order: PackedInt64Array = PackedInt64Array()
	for at: int in range(0, given.size(), EACH):
		if given[at + OWN_NUMBER] > share:
			continue
		low = minf(low, given[at + Y])
		high = maxf(high, given[at + Y])
		var column: int = clampi(floori((given[at + X] - area.position.x) * scale), 0, PARTS - 1)
		var row: int = clampi(floori((given[at + Z] - area.position.y) * scale), 0, PARTS - 1)
		var ends: int = OWN_STEPS - clampi(int(given[at + OWN_NUMBER] * OWN_STEPS), 0, OWN_STEPS)
		order.append(((row * PARTS + column) << PART_SHIFT) + (ends << OWN_SHIFT) + at)
	order.sort()
	for one: int in order:
		while _starts.size() <= one >> PART_SHIFT:
			_starts.append(floats.size())
		var at: int = one & ((1 << OWN_SHIFT) - 1)
		floats.append_array(given.slice(at, at + EACH))
	while _starts.size() <= PARTS * PARTS:
		_starts.append(floats.size())


func count() -> int:
	return floats.size() / EACH


## Gives `ring` the instances between `from` and `to` m of `eye`: all at once
## where they go to the same sheet, else part by part, and one by one only in
## the parts that lie across an edge. What `ring` would draw as nothing by now
## stays here. All get the number `batch`.
func hand_out(ring: ScatterRing, eye: Vector2, from: float, to: float, batch: int = 0) -> void:
	if floats.is_empty():
		return
	if RoundTheEye.nearest(area, eye) >= from and RoundTheEye.furthest(area, eye) <= to:
		var only: ScatterSheet = ring.sheet_for_all(area, _part(0).size, eye)
		if only != null and ring.least_own(RoundTheEye.nearest(area, eye)) <= 0.0:
			only.add(_in_batch(floats, batch), area, low, high)
			return
	for part: int in PARTS * PARTS:
		if _starts[part + 1] == _starts[part]:
			continue
		var here: Rect2 = _part(part)
		var nearest: float = RoundTheEye.nearest(here, eye)
		var furthest: float = RoundTheEye.furthest(here, eye)
		if nearest > to or furthest < from:
			continue
		var end: int = _end_of(_starts[part], _starts[part + 1], ring.least_own(nearest))
		var some: PackedFloat32Array = floats.slice(_starts[part], end)
		if nearest < from or furthest > to:
			some = _between(some, eye, from, to)
		if not some.is_empty():
			ring.sheet_for(here.get_center(), eye).add(_in_batch(some, batch), here, low, high)


static func _in_batch(some: PackedFloat32Array, batch: int) -> PackedFloat32Array:
	if batch == 0:
		return some
	var numbered: PackedFloat32Array = some.duplicate()
	for at: int in range(BATCH, numbered.size(), EACH):
		numbered[at] = batch
	return numbered


## Where those of a part from `first` to `last` end whose own number is at least
## `least`.
func _end_of(first: int, last: int, least: float) -> int:
	if least <= 0.0:
		return last
	var low_end: int = first / EACH
	var high_end: int = last / EACH
	while low_end < high_end:
		var middle: int = (low_end + high_end) / 2
		if floats[middle * EACH + OWN_NUMBER] >= least:
			low_end = middle + 1
		else:
			high_end = middle
	return low_end * EACH


static func _between(
	some: PackedFloat32Array, eye: Vector2, from: float, to: float
) -> PackedFloat32Array:
	var kept: PackedFloat32Array = PackedFloat32Array()
	for at: int in range(0, some.size(), EACH):
		var away: float = eye.distance_to(Vector2(some[at + X], some[at + Z]))
		if away >= from and away <= to:
			kept.append_array(some.slice(at, at + EACH))
	return kept


func _part(index: int) -> Rect2:
	var side: Vector2 = area.size / PARTS
	return Rect2(area.position + side * Vector2(index % PARTS, index / PARTS), side)
