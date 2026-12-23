class_name StubStandingMan
extends Node3D
## Peg's place, for tests: once the story has her fall, she is down for good
## a while later.

const FALL_SECONDS: float = 7.0

## Off: she never does as she is told.
var works: bool = true

var _down_at: float = INF


## Goes on to `now`, s.
func pass_time(now: float) -> void:
	if not works or Story.state.flag(&"cue.peg_falls") != StoryCue.FIRED:
		return
	if Story.state.flag(&"peg") == &"down":
		return
	if _down_at == INF:
		_down_at = now + FALL_SECONDS
	elif now >= _down_at:
		Story.change({&"peg": &"down"})
