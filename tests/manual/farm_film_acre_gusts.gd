extends RefCounted
## The wind at Cold Acre as farm_film_acre.gd needs it: when the loose sheet
## bangs, and until when the gust goes on that is blowing.

## A bang that is more than this after the last belongs to another gust, s.
const LULL: float = 2.0

## When the gust that blows now has its last bang, s.
var ends_at: float = -1.0
var _bangs_at: Array[float] = []


## Gusts of 3 to 6 bangs, 0.7 to 1.6 s apart, and lulls of 5 to 11 s.
func plan(from: float) -> void:
	var at: float = from
	for gust: int in 12:
		for bang: int in 3 + (gust * 2) % 4:
			_bangs_at.append(at)
			at += 0.7 + 0.3 * ((bang + gust) % 4)
		at += minf(5.0 + gust * 0.8, 11.0)


## How many bangs are due by `now`; they are over then.
func take_due(now: float) -> int:
	var due: int = 0
	while not _bangs_at.is_empty() and _bangs_at[0] <= now:
		_bangs_at.pop_front()
		due += 1
	return due


## The sheet has banged at `now`.
func note_bang(now: float) -> void:
	ends_at = now
	for bang: float in _bangs_at:
		if bang - ends_at > LULL:
			break
		ends_at = bang
