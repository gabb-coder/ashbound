class_name Holdable
extends Area3D
## Something in the yard a player can hold E on: a lid to lift, a rim to
## pack. On the Interactable layer and masked to nothing. The story's props
## make one, set what it is, and act on `completed`; HoldSearch finds the
## one in front of the local player and HoldJudge, on the host, decides.
##
## `is_open_to` is asked on the player's own peer (for the prompt) and again
## on the host (for the decision), so it may only read what every peer knows:
## Story, PlayerHealth and what this node holds.

## A hold on this ended as finished, by `peer_ids`. Raised on every peer;
## only the host may change the story because of it.
@warning_ignore("unused_signal")
signal completed(peer_ids: PackedInt32Array)

## How long after its sound could last have been heard and cut again nobody is
## tapping E any more, s.
const PAUSE: float = 1.0

## Its name in Story's holds, the same on every peer and never reused.
@export var id: StringName = &""
## What holding E here does, as the prompt says it: "Take a lid".
@export var prompt: String = ""
## How long one player takes, s. Each further player adds as much again, up
## to `most_holders`.
@export var seconds: float = 1.0
@export var most_holders: int = 1
## How far away a player may stand, m, from this node to their eyes.
@export var reach: float = 2.5

## (peer_id: int) -> bool. Whether that player may hold this now, apart from
## being near enough, alive and not already busy.
var is_open_to: Callable = func(_peer_id: int) -> bool: return true
## () -> float. The share already done, 0 to 1, that a hold starts from.
var progress: Callable = func() -> float: return 0.0
## (share: float) -> void. Host: called with the share done when a hold is
## let go, or its players change, before it is finished.
var keep_progress: Callable = func(_share: float) -> void: pass

## Until when beginning on it makes no further sound, ms on this machine's clock.
var _silent_until: int = 0
## How often in a row its sound was cut short, and when last, ms on that clock.
var _cuts: int = 0
var _cut_at: int = 0


func _init() -> void:
	collision_layer = PhysicsLayers.INTERACTABLE
	collision_mask = 0
	monitoring = false
	add_to_group(&"holdables")


## Whether beginning on it may be heard now: once for as long as it takes, so
## that tapping E is no louder than holding it. Asking counts as sounding.
func may_sound() -> bool:
	var now: int = Time.get_ticks_msec()
	if now < _silent_until:
		return false
	_silent_until = now + roundi(seconds * 1000.0)
	return true


## What sounded was cut short: in `after` s it may sound again, so that whoever
## takes hold in earnest is heard. Each further cut in a row doubles that, for
## whoever only taps E, up to as long as it takes; in a pause they are forgotten.
func was_cut_short(after: float) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _cut_at > roundi((seconds + PAUSE) * 1000.0):
		_cuts = 0
	var rest: float = minf(after * pow(2.0, _cuts), seconds)
	_silent_until = mini(_silent_until, now + roundi(rest * 1000.0))
	_cuts += 1
	_cut_at = now
