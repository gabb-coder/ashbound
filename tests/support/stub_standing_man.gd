class_name StubStandingMan
extends Node3D
## Peg's place, for tests: told to fall, she is down for good a while later.

const FALL_SECONDS: float = 7.0

var times_told: int = 0
## Off: she never does as she is told.
var works: bool = true
var now: float = 0.0

var _down_at: float = INF


func fall_on_cue() -> void:
	times_told += 1
	if works:
		_down_at = now + FALL_SECONDS


func pass_time(to: float) -> void:
	now = to
	if now >= _down_at:
		_down_at = INF
		Story.change({&"peg": &"down"})
