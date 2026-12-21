class_name LinkConditioner
extends RefCounted
## Stands in for a poor connection when testing: what one peer receives is
## held back, delivered unevenly, or lost. Only for checks; a real session
## never has one.

## A lost send on a reliable link is noticed and sent again a round trip
## later: the delay there and back.
const RESEND_DELAYS: float = 2.0

## Seconds every delivery is held back.
var delay: float = 0.0
## Extra seconds, up to this much and different each time, added to the
## delay.
var jitter: float = 0.0
## Share of deliveries that never arrive, 0 to 1. On a reliable link it is
## the share of sends that are lost and sent again instead.
var loss: float = 0.0
## Models an ordered reliable channel: nothing is dropped. Each loss costs a
## resend, a further 2 x delay plus up to `jitter` seconds, and nothing is
## released before what was submitted ahead of it. Off by default.
var reliable: bool = false
## Most resends one delivery waits for on a reliable link; past this it gets
## through.
var max_retransmits: int = 8

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _release_times: Array[float] = []
var _deliveries: Array[Callable] = []
# Latest release time handed out on a reliable link, in seconds.
var _last_release: float = -INF


func _init(seed_value: int = 0) -> void:
	_rng.seed = seed_value


## Takes something that just arrived at `now` (seconds). `deliver` runs later
## from release_due(), or, unless the link is reliable, never.
func submit(now: float, deliver: Callable) -> void:
	var release: float
	if reliable:
		release = _reliable_release(now)
	else:
		if _rng.randf() < loss:
			return
		release = now + delay + _rng.randf() * jitter
	var index: int = _release_times.bsearch(release, false)
	_release_times.insert(index, release)
	_deliveries.insert(index, deliver)


## Runs everything whose wait is over at `now`, earliest first. Returns how
## many ran.
func release_due(now: float) -> int:
	var released: int = 0
	while not _release_times.is_empty() and _release_times[0] <= now:
		_release_times.pop_front()
		var deliver: Callable = _deliveries.pop_front()
		deliver.call()
		released += 1
	return released


func pending_count() -> int:
	return _release_times.size()


## When something submitted at `now` gets through on a reliable link: after
## the delay, plus a round trip and fresh jitter for every send that was lost,
## and never before what was submitted ahead of it.
func _reliable_release(now: float) -> float:
	var release: float = now + delay + _rng.randf() * jitter
	var resends: int = 0
	while resends < max_retransmits and _rng.randf() < loss:
		release += RESEND_DELAYS * delay + _rng.randf() * jitter
		resends += 1
	release = maxf(release, _last_release)
	_last_release = release
	return release
