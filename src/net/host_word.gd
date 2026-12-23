class_name HostWord
extends RefCounted
## Something the host has told a player, and how long that player may go on as
## if it had not heard. For MovementJudge. Times are s on the host's clock.

var _limits: MovementLimits
## When it was said; NAN while there is nothing it could not have heard.
var _said_at: float = NAN
## How much of the time since then nothing came from the player.
var _silent_for: float = 0.0


func _init(limits: MovementLimits) -> void:
	_limits = limits


func say(now: float) -> void:
	_said_at = now
	_silent_for = 0.0


## It has heard, or it no longer matters.
func clear() -> void:
	_said_at = NAN


func is_out() -> bool:
	return not is_nan(_said_at)


## Nothing came from the player from `since` until `now`, so the word cannot
## have been getting through either.
func note_silence(since: float, now: float) -> void:
	var silence: float = now - maxf(since, _said_at)
	_silent_for = minf(_silent_for + silence, _limits.word_silence_seconds)


## Whether the player may still not know at `now`.
func may_be_unheard(now: float) -> bool:
	return is_out() and now - _said_at - _silent_for <= _limits.word_seconds


## Whether it was told and must know by `now`.
func must_be_heard(now: float) -> bool:
	return is_out() and not may_be_unheard(now)
