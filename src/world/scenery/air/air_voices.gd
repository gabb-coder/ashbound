class_name AirVoices
extends RefCounted
## Keeps the land quiet: of all that the wind moves, one thing at a time is
## heard, and then nothing for a while.

static var _last_at: float = -INF


## Whether something may be heard at `now`, s on the session clock, no sooner
## than `gap` after the last. If so, that is the last.
static func may_sound(now: float, gap: float) -> bool:
	# The clock begins anew with a session.
	if now >= _last_at and now - _last_at < gap:
		return false
	_last_at = now
	return true
