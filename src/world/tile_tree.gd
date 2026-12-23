class_name TileTree
extends RefCounted
## Which tiles of drawn ground a viewer needs: small ones with all the detail
## near by, ever bigger ones further off. A tile is named by a key (x, z,
## size): size 0 is the smallest, each next one twice as wide, and x and z
## count tiles of that size from the canonical origin.
##
## Ground far from the viewer is never cut finer than next to a tile one size
## different, so neighbours always fit (terrain_tile.gdshader). Tiles wholly on
## the pad are left out: its ground is part of the level.

var _streaming: GroundStreaming
var _pad: Rect2
## For each size, how near the viewer has to be for four smaller tiles to be
## drawn in place of one, m. That is so from a little further off than the
## smaller ones begin to show their own shape, by as far as the viewer may go
## before anyone looks again: so they always take over unseen.
var _splits_within: PackedFloat32Array = []


## `pad` is the level's own ground, canonical x and z.
func _init(streaming: GroundStreaming, pad: Rect2) -> void:
	_streaming = streaming
	_pad = pad
	# The smallest never splits.
	_splits_within.append(-INF)
	for size: int in range(1, streaming.tile_sizes):
		var side: float = side_of(Vector3i(0, 0, size))
		_splits_within.append(side * streaming.split_factor + streaming.reselect_distance)


## Side of a tile, m.
func side_of(key: Vector3i) -> float:
	return _streaming.smallest_tile << key.z


## The canonical x and z a tile covers.
func area_of(key: Vector3i) -> Rect2:
	var side: float = side_of(key)
	return Rect2(key.x * side, key.y * side, side, side)


## How far `eye` (canonical x and z) is from the nearest point of a tile, m.
func distance_to(key: Vector3i, eye: Vector2) -> float:
	var area: Rect2 = area_of(key)
	return eye.distance_to(eye.clamp(area.position, area.end))


## The tiles to have for a viewer at `eye` (canonical x and z). The value is
## true for a tile that is needed now, false for one that will be once the
## viewer has gone a little further.
func wanted(eye: Vector2) -> Dictionary[Vector3i, bool]:
	var found: Dictionary[Vector3i, bool] = {}
	for root: Vector3i in _roots(eye, _streaming.view_distance + _streaming.prefetch_distance):
		_want(root, eye, true, found)
	return found


## The tiles to draw for a viewer at `eye` out of those there are (the keys of
## `ready`). They never overlap, and leave no gap where there is anything to
## fill it: where a tile is still missing, the bigger one or the smaller ones
## that covered its ground stay.
func best(eye: Vector2, ready: Dictionary) -> Array[Vector3i]:
	var found: Array[Vector3i] = []
	for root: Vector3i in _roots(eye, _streaming.view_distance):
		if not _cover(root, eye, ready, found):
			_cover_partly(root, eye, ready, found)
	return found


## The biggest tiles that come within `reach` metres of `eye`, or may.
func _roots(eye: Vector2, reach: float) -> Array[Vector3i]:
	var size: int = _streaming.tile_sizes - 1
	var side: float = side_of(Vector3i(0, 0, size))
	var low: Vector2i = Vector2i(((eye - Vector2.ONE * reach) / side).floor())
	var high: Vector2i = Vector2i(((eye + Vector2.ONE * reach) / side).floor())
	var found: Array[Vector3i] = []
	for z: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			found.append(Vector3i(x, z, size))
	return found


func _want(
	key: Vector3i, eye: Vector2, is_needed: bool, found: Dictionary[Vector3i, bool]
) -> void:
	var area: Rect2 = area_of(key)
	var away: float = eye.distance_to(eye.clamp(area.position, area.end))
	# The viewer may come nearer, or leave.
	var nearer: float = away - _streaming.prefetch_distance
	var further: float = away + _streaming.prefetch_distance
	if nearer >= _streaming.view_distance or _pad.encloses(area):
		return
	is_needed = is_needed and away < _streaming.view_distance
	var near: float = _splits_within[key.z]
	var splits: bool = away < near
	if further >= near:
		found[key] = is_needed and not splits
	if nearer < near:
		for child: int in 4:
			_want(_child(key, child), eye, is_needed and splits, found)


## Adds to `found` what covers tile `key`. Returns whether anything can.
func _cover(key: Vector3i, eye: Vector2, ready: Dictionary, found: Array[Vector3i]) -> bool:
	var area: Rect2 = area_of(key)
	var away: float = eye.distance_to(eye.clamp(area.position, area.end))
	if away >= _streaming.view_distance or _pad.encloses(area):
		return true
	var splits: bool = away < _splits_within[key.z]
	if splits and _cover_with_children(key, eye, ready, found):
		return true
	if ready.has(key):
		found.append(key)
		return true
	return not splits and _cover_with_children(key, eye, ready, found)


## The four smaller tiles in place of `key`: all of them, or none.
func _cover_with_children(
	key: Vector3i, eye: Vector2, ready: Dictionary, found: Array[Vector3i]
) -> bool:
	if key.z == 0:
		return false
	var before: int = found.size()
	for child: int in 4:
		if not _cover(_child(key, child), eye, ready, found):
			found.resize(before)
			return false
	return true


## What there is of the tiles that belong in place of `key`, which nothing
## covers as a whole.
func _cover_partly(
	key: Vector3i, eye: Vector2, ready: Dictionary, found: Array[Vector3i]
) -> void:
	if distance_to(key, eye) >= _splits_within[key.z]:
		return
	for index: int in 4:
		var child: Vector3i = _child(key, index)
		if not _cover(child, eye, ready, found):
			_cover_partly(child, eye, ready, found)


static func _child(key: Vector3i, index: int) -> Vector3i:
	return Vector3i(key.x * 2 + (index & 1), key.y * 2 + (index >> 1), key.z - 1)
