class_name MovementAllowance
extends RefCounted
## How far a player may still have moved by now, counted on one clock: earned
## with time, spent by moving, and never saved up beyond a little slack. For
## MovementJudge. Distances are metres, times s.

## Left to move across the ground; below zero is how much was missing.
var distance: float = 0.0
## Left to rise.
var climb: float = 0.0
## The moment on its clock up to which this has been earned.
var counted_to: float = -INF

## Nothing more is earned once this long has gone by without a move, s.
var longest_wait: float

var _limits: MovementLimits
## Extra slack, s of movement.
var _spare_seconds: float


func _init(limits: MovementLimits, spare_seconds: float, wait: float = INF) -> void:
	longest_wait = wait
	_limits = limits
	_spare_seconds = spare_seconds


## All the slack there is, as of `now`.
func fill(now: float) -> void:
	distance = INF
	climb = INF
	counted_to = now


## What would be left after moving by `moved` by `time`, where the player can
## go `speed` across the ground and gain height at `climb_speed`, m/s, or not
## at all if not `can_climb`. Height lost buys distance too, since a steep
## slope or a fall carries a body along, if no faster than fastest_drop. It is
## also given back to rise by again, of which no more than the slack is kept:
## hopping about on a face too steep to climb costs nothing, and gains nothing.
func after(
	moved: Vector3, time: float, speed: float, climb_speed: float, can_climb: bool
) -> MovementAllowance:
	var elapsed: float = clampf(time - counted_to, 0.0, longest_wait)
	var slack: float = _limits.distance_slack + speed * _spare_seconds
	var climb_slack: float = _limits.climb_slack + climb_speed * _spare_seconds
	var fallen: float = maxf(-moved.y, 0.0) * _limits.distance_per_drop
	fallen = minf(fallen, _limits.fastest_drop * elapsed)
	var climbed: float = climb_speed * elapsed if can_climb else 0.0
	var next: MovementAllowance = MovementAllowance.new(_limits, _spare_seconds, longest_wait)
	next.distance = minf(distance, slack) + maxf(speed * elapsed, fallen)
	next.distance -= Vector2(moved.x, moved.z).length()
	next.climb = minf(climb, climb_slack) + climbed - moved.y
	next.counted_to = maxf(time, counted_to)
	return next


func is_enough() -> bool:
	return distance >= 0.0 and climb >= 0.0


## The same with nothing owed: the other clock's word was good enough.
func settled() -> MovementAllowance:
	distance = maxf(distance, 0.0)
	climb = maxf(climb, 0.0)
	return self
