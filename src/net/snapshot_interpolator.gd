class_name SnapshotInterpolator
extends RefCounted
## Smooths a remote player's movement. State arrives in bursts a few times a
## second; sampling slightly in the past lets the gaps be filled by blending
## between the two updates on either side of that moment.

## Updates kept. At 20 updates a second this is over a second of history.
const MAX_SNAPSHOTS: int = 32

var _times: Array[float] = []
var _positions: Array[Vector3] = []
var _yaws: Array[float] = []
var _pitches: Array[float] = []

## Results of the last sample() call.
var position: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var pitch: float = 0.0


func is_empty() -> bool:
	return _times.is_empty()


## `time` is when the update arrived, in seconds on a steadily increasing
## clock. Updates that are not newer than the latest one are dropped.
func push(time: float, new_position: Vector3, new_yaw: float, new_pitch: float) -> void:
	if not _times.is_empty() and time <= _times[-1]:
		return
	_times.append(time)
	_positions.append(new_position)
	_yaws.append(new_yaw)
	_pitches.append(new_pitch)
	if _times.size() > MAX_SNAPSHOTS:
		_times.pop_front()
		_positions.pop_front()
		_yaws.pop_front()
		_pitches.pop_front()


## Fills position, yaw and pitch for the given moment. Before the oldest
## update it holds the oldest; after the newest it holds the newest rather
## than guessing ahead. Returns false when nothing has arrived yet.
func sample(time: float) -> bool:
	if _times.is_empty():
		return false
	var later: int = 0
	while later < _times.size() and _times[later] <= time:
		later += 1
	var earlier: int = clampi(later - 1, 0, _times.size() - 1)
	later = clampi(later, 0, _times.size() - 1)

	var span: float = _times[later] - _times[earlier]
	var weight: float = clampf((time - _times[earlier]) / span, 0.0, 1.0) if span > 0.0 else 0.0
	position = _positions[earlier].lerp(_positions[later], weight)
	yaw = lerp_angle(_yaws[earlier], _yaws[later], weight)
	pitch = lerpf(_pitches[earlier], _pitches[later], weight)
	return true
