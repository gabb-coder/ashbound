class_name SnapshotInterpolator
extends RefCounted
## Smooths a remote player's movement. State arrives in bursts a few times a
## second; sampling slightly in the past lets the gaps be filled by blending
## between the two updates on either side of that moment. When an update is
## late or lost, the body carries on along its last heading for a moment
## instead of freezing.

## Updates kept. At 20 updates a second this is over a second of history.
const MAX_SNAPSHOTS: int = 32

## How long past the newest update the body keeps moving at its last speed,
## in seconds. Covers an update or two going missing; after that it stops.
var max_extrapolation: float = 0.1

var _times: Array[float] = []
var _positions: Array[Vector3] = []
var _yaws: Array[float] = []
var _pitches: Array[float] = []
var _flags: Array[int] = []

## Results of the last sample() call.
var position: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var pitch: float = 0.0
## Metres per second between the two updates around the sampled moment; zero
## while holding still on a single update.
var velocity: Vector3 = Vector3.ZERO
## The flags of the update at or before the sampled moment. They are never
## blended, so a change of stance shows exactly as late as the movement.
var flags: int = 0


func is_empty() -> bool:
	return _times.is_empty()


## `time` is the moment the update belongs to, in seconds on a steadily
## increasing clock. Updates that are not newer than the latest one are
## dropped.
func push(
	time: float, new_position: Vector3, new_yaw: float, new_pitch: float, new_flags: int = 0
) -> void:
	if not _times.is_empty() and time <= _times[-1]:
		return
	_times.append(time)
	_positions.append(new_position)
	_yaws.append(new_yaw)
	_pitches.append(new_pitch)
	_flags.append(new_flags)
	if _times.size() > MAX_SNAPSHOTS:
		_times.pop_front()
		_positions.pop_front()
		_yaws.pop_front()
		_pitches.pop_front()
		_flags.pop_front()


## Fills position, yaw, pitch, velocity and flags for the given moment.
## Before the oldest update it holds the oldest. After the newest it carries
## on at the last speed for up to `max_extrapolation` seconds, then stops.
## Returns false when nothing has arrived yet.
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
	flags = _flags[earlier]
	var between: bool = span > 0.0 and time >= _times[earlier] and time <= _times[later]
	velocity = (_positions[later] - _positions[earlier]) / span if between else Vector3.ZERO
	if time > _times[-1] and _times.size() > 1:
		_carry_on(time - _times[-1])
	return true


## Moves the sampled position past the newest update, `overdue` seconds
## after it, along the heading of the last two updates.
func _carry_on(overdue: float) -> void:
	var last_span: float = _times[-1] - _times[-2]
	var last_velocity: Vector3 = (_positions[-1] - _positions[-2]) / last_span
	position += last_velocity * minf(overdue, max_extrapolation)
	velocity = last_velocity if overdue <= max_extrapolation else Vector3.ZERO
