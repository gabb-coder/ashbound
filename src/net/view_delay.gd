class_name ViewDelay
extends RefCounted
## How far in the past a client draws host-driven movers (D_e), in seconds.
## Each snapshot's lateness is its arrival time minus its send stamp, both on
## this client's session clock. The delay aims at the worst lateness of the
## last few seconds plus one send interval and a margin, so the snapshot
## after the drawn moment has nearly always arrived. Once enough snapshots
## have been seen it moves toward that aim at a limited rate: quickly up,
## slowly down, so a lag spike briefly slows movers instead of freezing them
## and the drift back is too slow to see.

var _settings: RemoteViewSettings
# Arrival time and lateness of each remembered snapshot, oldest first, s.
var _arrivals: Array[float] = []
var _lateness: Array[float] = []
var _accepted: int = 0
var _seeded: bool = false
var _current: float = 0.0


func _init(settings: RemoteViewSettings) -> void:
	_settings = settings
	reset()


## Notes one snapshot sent at `sent_at` that arrived at `arrived_at`, both on
## this client's session clock, s. Readings outside the floor and ceiling in
## the settings, or not finite, are ignored.
func note_arrival(sent_at: float, arrived_at: float) -> void:
	var lateness: float = arrived_at - sent_at
	if not is_finite(lateness):
		return
	if lateness < _settings.lateness_floor or lateness > _settings.lateness_ceiling:
		return
	_arrivals.append(arrived_at)
	_lateness.append(lateness)
	var oldest_kept: float = arrived_at - _settings.lateness_window_seconds
	while not _arrivals.is_empty() and _arrivals[0] < oldest_kept:
		_arrivals.pop_front()
		_lateness.pop_front()
	_accepted += 1
	if not _seeded and _accepted >= _settings.seed_samples:
		_seeded = true
		_current = target()


## The session clock was just set forward by `delta` seconds (back if
## negative). Shifts every remembered reading with it, and the delay too so
## the drawn moment does not jump, though never past the delay's limits.
func note_clock_step(delta: float) -> void:
	if not is_finite(delta):
		return
	_current = clampf(_current + delta, _settings.min_view_delay, _settings.max_view_delay)
	for index: int in _lateness.size():
		_lateness[index] += delta
		_arrivals[index] += delta


## Moves the delay toward its aim over `delta` seconds of frame time and
## returns it, s. Until enough snapshots have been seen it follows the aim
## directly.
func step(delta: float) -> float:
	var aim: float = target()
	if not _seeded:
		_current = aim
	elif aim > _current:
		_current = minf(aim, _current + _settings.slew_up * delta)
	else:
		_current = maxf(aim, _current - _settings.slew_down * delta)
	return _current


## The delay last returned by step(), or set by seeding or a clock step, s.
func current() -> float:
	return _current


## The delay aimed at: the worst remembered lateness plus one send interval
## and the margin, within the settings' limits, s. With nothing remembered it
## is the largest delay allowed.
func target() -> float:
	if _lateness.is_empty():
		return _settings.max_view_delay
	var worst: float = _lateness.max()
	var aim: float = worst + 1.0 / _settings.send_rate_hz + _settings.view_margin_seconds
	return clampf(aim, _settings.min_view_delay, _settings.max_view_delay)


## True once `seed_samples` snapshots have been noted since the last reset.
func is_seeded() -> bool:
	return _seeded


## Forgets every reading, as at the start of a session.
func reset() -> void:
	_arrivals.clear()
	_lateness.clear()
	_accepted = 0
	_seeded = false
	_current = _settings.max_view_delay
