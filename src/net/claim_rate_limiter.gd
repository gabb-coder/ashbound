class_name ClaimRateLimiter
extends RefCounted
## Caps how fast each peer's shots (hit claims, or shot reports) are
## accepted. Every peer has a budget of shots that refills at the weapon's
## fire rate; a small reserve absorbs ones that arrive bunched together by
## the network.

## Shots a peer may have accepted in one burst.
const BURST_SHOTS: float = 4.0

var _budgets: Dictionary[int, float] = {}
var _last_seen: Dictionary[int, float] = {}


## Spends one shot of the peer's budget if it has one. `now` is in seconds on
## any steadily increasing clock.
func allow(peer_id: int, seconds_per_shot: float, now: float) -> bool:
	var elapsed: float = now - _last_seen.get(peer_id, now)
	var budget: float = _budgets.get(peer_id, BURST_SHOTS) + elapsed / seconds_per_shot
	budget = minf(budget, BURST_SHOTS)
	_last_seen[peer_id] = now
	var allowed: bool = budget >= 1.0
	_budgets[peer_id] = budget - 1.0 if allowed else budget
	return allowed


func forget(peer_id: int) -> void:
	_budgets.erase(peer_id)
	_last_seen.erase(peer_id)
