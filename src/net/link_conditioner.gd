class_name LinkConditioner
extends RefCounted
## Stands in for a poor connection when testing: what one peer receives is
## held back, delivered unevenly, or lost. Only for checks; a real session
## never has one.

## Seconds every delivery is held back.
var delay: float = 0.0
## Extra seconds, up to this much and different each time, added to the
## delay.
var jitter: float = 0.0
## Share of deliveries that never arrive, 0 to 1.
var loss: float = 0.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _release_times: Array[float] = []
var _deliveries: Array[Callable] = []


func _init(seed_value: int = 0) -> void:
	_rng.seed = seed_value


## Takes something that just arrived at `now` (seconds). `deliver` runs later
## from release_due(), or never.
func submit(now: float, deliver: Callable) -> void:
	if _rng.randf() < loss:
		return
	var release: float = now + delay + _rng.randf() * jitter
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
