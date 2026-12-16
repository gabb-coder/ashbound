class_name RemoteClock
extends RefCounted
## Places another peer's updates on this peer's clock. Each update says when
## it was sent; arrival times alone would carry the connection's jitter
## straight into how that player is drawn.
##
## The gap between sending and arriving is the two clocks' difference plus
## the trip. The smallest gap seen is the trip at its quickest, so mapping
## every update by that gap keeps their spacing exactly as it was sent.

## How fast the remembered gap may grow, in seconds per second, so that two
## clocks running at slightly different rates do not drift apart.
var drift_allowance: float = 0.001
## An update arriving this many seconds later than the remembered gap
## predicts means the gap itself is stale, so it is measured afresh.
var resync_after: float = 1.0

var _gap: float = 0.0
var _last_arrival: float = 0.0
var _has_gap: bool = false


## Returns the moment on this peer's clock that an update sent at `sent_at`
## (the sender's clock) belongs to. `arrived_at` is this peer's clock. The
## result is never later than `arrived_at`. All in seconds.
func to_local(sent_at: float, arrived_at: float) -> float:
	var gap: float = arrived_at - sent_at
	if not _has_gap or gap - _gap > resync_after:
		_gap = gap
	else:
		_gap = minf(gap, _gap + drift_allowance * maxf(arrived_at - _last_arrival, 0.0))
	_has_gap = true
	_last_arrival = arrived_at
	return sent_at + _gap
