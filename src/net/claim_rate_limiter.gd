class_name ClaimRateLimiter
extends RefCounted
## Caps how fast each peer's shots (hit claims, or shot reports) are
## accepted. Every peer has a budget of shots that refills at the weapon's
## fire rate, plus a small reserve.
##
## The budget runs on when shots were fired, not when they arrive, so a
## burst that the network or a stalled frame delivers all at once is still
## honest. Callers must first turn down fire times that have not come yet on
## their own clock; otherwise a peer could claim time that has not passed.

## Shots a peer may have accepted in one burst.
const BURST_SHOTS: float = 4.0

var _budgets: Dictionary[int, float] = {}
var _last_seen: Dictionary[int, float] = {}


## Spends one shot of the peer's budget if it has one. `fired_at` is when
## the shot was fired, in seconds on one clock for all of that peer's shots.
## Shots may come out of order: only time beyond the latest shot seen so far
## refills the budget.
func allow(peer_id: int, seconds_per_shot: float, fired_at: float) -> bool:
	var latest: float = _last_seen.get(peer_id, fired_at)
	var elapsed: float = maxf(fired_at - latest, 0.0)
	var budget: float = _budgets.get(peer_id, BURST_SHOTS) + elapsed / seconds_per_shot
	budget = minf(budget, BURST_SHOTS)
	_last_seen[peer_id] = maxf(latest, fired_at)
	var allowed: bool = budget >= 1.0
	_budgets[peer_id] = budget - 1.0 if allowed else budget
	return allowed


func forget(peer_id: int) -> void:
	_budgets.erase(peer_id)
	_last_seen.erase(peer_id)
