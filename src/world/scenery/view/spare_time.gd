class_name SpareTime
extends RefCounted
## How much of a frame may go into the scenery that is still missing when the
## world is shown: more from frame to frame for as long as the frames come as
## fast as they did, and at once much less when they do not. So a machine that
## has the time brings the land in sooner, and one that has none stays smooth.
## Where it was too much it remembers, and hardly tries again: or the frames of
## a machine with a little to spare would stumble several times a second.
##
## Knows nothing of what it is spent on. Times are ms, frames s.

var _settings: SpareTimeSettings
var _spent: float = 0.0
## No more than this is spent, for that was too much.
var _ceiling: float = INF
## How long frames are just now, and how long they were at their best, s.
var _lately: float = 0.0
var _usual: float = 0.0
var _frames: int = 0
var _was_late: bool = false


func _init(settings: SpareTimeSettings) -> void:
	_settings = settings


## Another world, or another place: what is drawn there may leave more time.
func arrive() -> void:
	_ceiling = INF
	begin()


## Something is missing anew. The machine is still the same.
func begin() -> void:
	_spent = 0.0
	_frames = 0
	_was_late = false


## The time there is in this frame, between `least` and `most`, when the one
## before took `frame`.
func in_frame(frame: float, least: float, most: float) -> float:
	_frames += 1
	_lately = frame if _frames == 1 else lerpf(_lately, frame, _settings.counts)
	_ceiling += _settings.regained
	if _frames <= _settings.looks_at:
		_usual = _lately
		_spent = least
	elif _lately > _usual * _settings.late:
		if not _was_late:
			_ceiling = minf(_ceiling, _spent - _settings.stays_below)
		_was_late = true
		_spent *= _settings.cut
	else:
		_was_late = false
		_spent += _settings.more
		_usual = minf(_usual, _lately)
	_ceiling = maxf(_ceiling, least)
	_spent = clampf(_spent, least, maxf(least, minf(most, _ceiling)))
	return _spent
