class_name HostPulse
extends RefCounted
## Tells a client that its host has gone quiet. A host sends several times a
## second, so seconds without a word mean that its game has stopped, or that
## the connection has: the session looks frozen well before it counts as lost.

## How long the host may be quiet before it counts as silent, s. Longer than
## the 2 s between two answers about the time (SessionClock.steady_seconds),
## which come even when nothing else does.
var silent_after_seconds: float = 5.0

## Whether the host counts as silent.
var is_silent: bool = false

var _quiet_seconds: float = 0.0


## Something from the host arrived.
func heard() -> void:
	_quiet_seconds = 0.0


## `delta` seconds of this peer's game passed. Counting those, rather than
## reading a clock, keeps this peer's own standstill (a laptop asleep) from
## being taken for the host's. Returns whether `is_silent` changed.
func tick(delta: float) -> bool:
	_quiet_seconds += delta
	var was_silent: bool = is_silent
	is_silent = _quiet_seconds >= silent_after_seconds
	return is_silent != was_silent


func reset() -> void:
	_quiet_seconds = 0.0
	is_silent = false
