class_name NetClock
extends RefCounted
## The session's shared clock: the host's time, as this peer estimates it.
##
## A client asks the host what time it is and takes the answer to be half the
## round trip old. The quickest round trip pins the host's clock down most
## tightly, so only an answer at least that quick moves the estimate, unless
## the two clocks have been put out of step since: a computer that slept wakes
## up with its own behind. On the host itself the two clocks are the same. All
## times are in seconds.

## How much worse the best round trip is assumed to get per second since it
## was measured, so that an old lucky answer does not hold the estimate
## forever while the two clocks drift.
var staleness_per_second: float = 0.001

var _offset: float = 0.0
var _best_trip: float = INF
var _best_at: float = 0.0
var _answers: int = 0


## Records one answer from the host: asked at `sent_at` and received at
## `received_at` on this peer's clock, when the host's clock read `host_time`.
func add_answer(sent_at: float, host_time: float, received_at: float) -> void:
	var trip: float = received_at - sent_at
	if trip < 0.0 or not is_finite(host_time):
		return
	_answers += 1
	var drift: float = (received_at - _best_at) * staleness_per_second
	var offset: float = host_time + trip * 0.5 - received_at
	# Each answer is right to within half its trip.
	var is_out_of_step: bool = absf(offset - _offset) > (_best_trip + trip) * 0.5 + drift
	if trip > _best_trip + drift and not is_out_of_step:
		return
	_best_trip = trip
	_best_at = received_at
	_offset = offset


## The session time at `local_time` on this peer's clock.
func to_session(local_time: float) -> float:
	return local_time + _offset


## This peer's clock at `session_time`.
func to_local(session_time: float) -> float:
	return session_time - _offset


## False until the host has answered at least once.
func is_synced() -> bool:
	return _answers > 0


## The round trip of the answer the estimate rests on.
func get_round_trip() -> float:
	return _best_trip


func reset() -> void:
	_offset = 0.0
	_best_trip = INF
	_best_at = 0.0
	_answers = 0
