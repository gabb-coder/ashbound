class_name PegFalls
extends Node
## Peg's three falls, on the host: from the cue `peg_falls` on she goes down,
## gets up, goes down, gets up, and goes down for good, which the story then
## says (`peg` = `down`, and `lying.peg`, the way she fell). Someone who shoots her down in between has only
## brought the next fall forward.
##
## Taken up again from the start by whoever carries on a story in which the
## cue has come and she is still up.

const CUE: StringName = &"cue.peg_falls"

@export var feel: StoryFeel

@export var peg: StandingMan

var _under_way: bool = false
var _falls_left: int = 0
var _was_standing: bool = false
var _standing_for: float = 0.0


func _physics_process(delta: float) -> void:
	if peg == null or not Story.is_active() or not Story.is_host():
		return
	if Story.state.flag(CUE) != StoryCue.FIRED or Story.state.flag(&"peg") == StandingMan.DOWN:
		_under_way = false
		return
	if not _under_way:
		_under_way = true
		_falls_left = feel.peg_falls
		# She falls at once, or is down already and that was the first.
		_was_standing = true
		_standing_for = feel.peg_up_seconds
	_go_on(delta)


func _go_on(delta: float) -> void:
	_standing_for += delta
	if peg.is_standing():
		if not _was_standing:
			_standing_for = 0.0
		elif _standing_for >= feel.peg_up_seconds:
			peg.fall_on_cue()
	if _was_standing and not peg.is_standing():
		_on_fallen()
	_was_standing = peg.is_standing()


func _on_fallen() -> void:
	_falls_left -= 1
	if _falls_left > 0:
		peg.rise_after(feel.peg_down_seconds)
	else:
		Story.change({
			StandingMan.PEG: StandingMan.DOWN, StandingMan.PEG_LIES: peg.get_fall_way(),
		})
