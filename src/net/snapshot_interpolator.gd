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
## The least time taken to lie between two updates when working out that
## speed, in seconds: one send interval. A sender that catches up after a
## slow frame stamps two updates a few milliseconds apart, however far it
## moved between them.
var shortest_span: float = 0.05
## An update more than this far from the one before it is a jump (a teleport
## or a correction), in metres. The body is never blended or carried across a
## jump: it holds where it was until the jump's moment, then appears at the
## new place. INF (the default) treats nothing as a jump.
var snap_distance: float = INF

var _times: Array[float] = []
var _positions: Array[Vector3] = []
var _yaws: Array[float] = []
var _pitches: Array[float] = []
var _flags: Array[int] = []
var _snaps: Array[bool] = []
# Time of the newest jump just_snapped() has already reported, in seconds.
var _reported_snap: float = -INF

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
## dropped, and false returned. `jump` marks the update as a jump however
## near it is (a teleport the owner of the updates knows of).
func push(
	time: float, new_position: Vector3, new_yaw: float, new_pitch: float, new_flags: int = 0,
	jump: bool = false,
) -> bool:
	if not _times.is_empty() and time <= _times[-1]:
		return false
	var far: bool = not _times.is_empty() and new_position.distance_to(_positions[-1]) > snap_distance
	_snaps.append(not _times.is_empty() and (jump or far))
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
		_snaps.pop_front()
	return true


## Fills position, yaw, pitch, velocity and flags for the given moment.
## Before the oldest update it holds the oldest. After the newest it carries
## on at the last speed for up to `max_extrapolation` seconds, then stops.
## Just before a jump it holds the update before it, still; from the jump's
## moment it shows the update after it, and a jump is never carried on.
## Returns false when nothing has arrived yet.
func sample(time: float) -> bool:
	if _times.is_empty():
		return false
	var later: int = 0
	while later < _times.size() and _times[later] <= time:
		later += 1
	var earlier: int = clampi(later - 1, 0, _times.size() - 1)
	later = clampi(later, 0, _times.size() - 1)
	if later != earlier and _snaps[later]:
		_hold(earlier)
		return true

	var span: float = _times[later] - _times[earlier]
	var weight: float = clampf((time - _times[earlier]) / span, 0.0, 1.0) if span > 0.0 else 0.0
	position = _positions[earlier].lerp(_positions[later], weight)
	yaw = lerp_angle(_yaws[earlier], _yaws[later], weight)
	pitch = lerpf(_pitches[earlier], _pitches[later], weight)
	flags = _flags[earlier]
	var between: bool = span > 0.0 and time >= _times[earlier] and time <= _times[later]
	velocity = (_positions[later] - _positions[earlier]) / span if between else Vector3.ZERO
	if time > _times[-1] and _times.size() > 1 and not _snaps[-1]:
		_carry_on(time - _times[-1])
	return true


## True the first time it is asked at a `time` at or after a jump it has not
## reported yet, so a figure can restart its stride when it reappears.
func just_snapped(time: float) -> bool:
	var index: int = _times.size() - 1
	while index >= 0 and (_times[index] > time or not _snaps[index]):
		index -= 1
	if index < 0 or _times[index] <= _reported_snap:
		return false
	_reported_snap = _times[index]
	return true


## Shows the update at `index` exactly, standing still.
func _hold(index: int) -> void:
	position = _positions[index]
	yaw = _yaws[index]
	pitch = _pitches[index]
	flags = _flags[index]
	velocity = Vector3.ZERO


## Moves the sampled position past the newest update, `overdue` seconds
## after it, along the heading of the last two updates.
func _carry_on(overdue: float) -> void:
	var last_span: float = maxf(_times[-1] - _times[-2], shortest_span)
	var last_velocity: Vector3 = (_positions[-1] - _positions[-2]) / last_span
	position += last_velocity * minf(overdue, max_extrapolation)
	velocity = last_velocity if overdue <= max_extrapolation else Vector3.ZERO
