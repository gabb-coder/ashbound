class_name PositionHistory
extends RefCounted
## A ring of recent poses of one thing: at each stamp, K points and K radii
## (one per channel, such as one per hitbox). The host keeps one per moving
## target so it can ask where that target stood at any recent moment.
##
## Points are canonical world positions (WorldOrigin.to_world) and stamps are
## seconds on one clock for the whole ring, both as the caller gives them.
## Pure: holds no scene references.

## Where a sampled time fell relative to what the ring holds.
enum Coverage {
	## Nothing recorded yet; the outputs were left untouched.
	EMPTY,
	## Between the oldest and newest stamps; the pose was interpolated.
	INSIDE,
	## Older than the oldest stamp; the oldest pose was given.
	BEFORE_OLDEST,
	## Newer than the newest stamp; the newest pose was given.
	AFTER_NEWEST,
}

var _channels: int
var _capacity: int
## Stamps, s. f64 keeps millisecond precision over a long session.
var _times: PackedFloat64Array = PackedFloat64Array()
## Points, `_channels` per entry, canonical metres.
var _points: PackedVector3Array = PackedVector3Array()
## Radii, `_channels` per entry, m.
var _radii: PackedFloat32Array = PackedFloat32Array()
## Physical index of the oldest entry.
var _head: int = 0
var _count: int = 0


## `channels` is K, the points per entry; `capacity` the most entries kept.
func _init(channels: int, capacity: int) -> void:
	_channels = maxi(channels, 1)
	_capacity = maxi(capacity, 1)
	_times.resize(_capacity)
	_points.resize(_capacity * _channels)
	_radii.resize(_capacity * _channels)


func channels() -> int:
	return _channels


func capacity() -> int:
	return _capacity


## Adds the pose at `stamp`, dropping the oldest when full. Stores nothing and
## returns false when `stamp` is not newer than the newest entry (clocks that
## step back) or the arrays do not hold exactly K values.
func record(stamp: float, points: PackedVector3Array, radii: PackedFloat32Array) -> bool:
	if not is_finite(stamp) or points.size() != _channels or radii.size() != _channels:
		return false
	if _count > 0 and stamp <= newest_time():
		return false
	var slot: int
	if _count < _capacity:
		slot = (_head + _count) % _capacity
		_count += 1
	else:
		slot = _head
		_head = (_head + 1) % _capacity
	_times[slot] = stamp
	var base: int = slot * _channels
	for channel: int in _channels:
		_points[base + channel] = points[channel]
		_radii[base + channel] = radii[channel]
	return true


## Writes the pose at `time` into `out_points` and `out_radii` (resized to K)
## and says how the time was covered. Between two entries the points are
## interpolated and each radius is the larger of the two. Outside the ring the
## nearest entry is given; when empty nothing is written.
func sample(
	time: float, out_points: PackedVector3Array, out_radii: PackedFloat32Array
) -> Coverage:
	if _count == 0:
		return Coverage.EMPTY
	if out_points.size() != _channels:
		out_points.resize(_channels)
	if out_radii.size() != _channels:
		out_radii.resize(_channels)
	if time < oldest_time():
		_copy_entry(0, out_points, out_radii)
		return Coverage.BEFORE_OLDEST
	if time > newest_time():
		_copy_entry(_count - 1, out_points, out_radii)
		return Coverage.AFTER_NEWEST
	var older: int = _last_at_or_before(time)
	if older == _count - 1:
		_copy_entry(older, out_points, out_radii)
		return Coverage.INSIDE
	var older_time: float = _time_at(older)
	var weight: float = (time - older_time) / (_time_at(older + 1) - older_time)
	var older_base: int = _physical(older) * _channels
	var newer_base: int = _physical(older + 1) * _channels
	for channel: int in _channels:
		out_points[channel] = _points[older_base + channel].lerp(
			_points[newer_base + channel], weight
		)
		out_radii[channel] = maxf(_radii[older_base + channel], _radii[newer_base + channel])
	return Coverage.INSIDE


## The oldest stamp, s; NAN when empty.
func oldest_time() -> float:
	return _time_at(0) if _count > 0 else NAN


## The newest stamp, s; NAN when empty.
func newest_time() -> float:
	return _time_at(_count - 1) if _count > 0 else NAN


func size() -> int:
	return _count


func is_empty() -> bool:
	return _count == 0


func clear() -> void:
	_head = 0
	_count = 0


## Physical slot of the entry `index` places after the oldest.
func _physical(index: int) -> int:
	return (_head + index) % _capacity


func _time_at(index: int) -> float:
	return _times[_physical(index)]


## The newest entry stamped at or before `time`, which must not be older than
## the oldest stamp.
func _last_at_or_before(time: float) -> int:
	var low: int = 0
	var high: int = _count - 1
	while low < high:
		var middle: int = (low + high + 1) >> 1
		if _time_at(middle) <= time:
			low = middle
		else:
			high = middle - 1
	return low


func _copy_entry(index: int, out_points: PackedVector3Array, out_radii: PackedFloat32Array) -> void:
	var base: int = _physical(index) * _channels
	for channel: int in _channels:
		out_points[channel] = _points[base + channel]
		out_radii[channel] = _radii[base + channel]
