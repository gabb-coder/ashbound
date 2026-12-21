class_name TickClock
extends RefCounted
## Stamps physics ticks on the session clock, once per tick. Stamps follow
## the clock but are spaced a tick apart, so they keep counting while the
## clock reads the same through a burst of ticks run in one frame. If the
## stamps drift more than `reanchor_seconds` from the clock, the next stamp
## starts again from the clock's reading. A stamp is always later than the
## one before, by at least a quarter of a tick, even when the clock is set
## back. Seconds throughout.

## The least a stamp moves on from the one before, in ticks.
const MIN_STEP_TICKS: float = 0.25

var _ticks_per_second: int
var _reanchor_seconds: float
var _anchor: float = 0.0
var _ticks_since_anchor: int = 0
var _last: float = -INF
var _started: bool = false


## `ticks_per_second` is the physics rate, Hz. `reanchor_seconds` is how far
## the stamps may drift from the clock before they start again from it, s.
func _init(ticks_per_second: int, reanchor_seconds: float) -> void:
	_ticks_per_second = maxi(ticks_per_second, 1)
	_reanchor_seconds = reanchor_seconds


## Call once at the start of every physics tick with the clock's reading,
## `now` (s). Returns this tick's stamp, s.
func advance(now: float) -> float:
	var tick: float = 1.0 / _ticks_per_second
	_ticks_since_anchor += 1
	var stamp: float = _anchor + _ticks_since_anchor * tick
	if not _started or absf(stamp - now) > _reanchor_seconds:
		_anchor = now
		_ticks_since_anchor = 0
		stamp = now
		_started = true
	stamp = maxf(stamp, _last + MIN_STEP_TICKS * tick)
	_last = stamp
	return stamp


## This tick's stamp, s; 0 before the first advance().
func current() -> float:
	return _last if _started else 0.0


## Forgets every stamp: the next advance() starts from the clock, even if
## that is earlier than the stamps given so far.
func reset() -> void:
	_anchor = 0.0
	_ticks_since_anchor = 0
	_last = -INF
	_started = false
