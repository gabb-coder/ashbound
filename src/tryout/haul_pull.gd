class_name HaulPull
extends RefCounted
## How somebody heavy comes along behind a fetcher: thrown down, heaved
## loose, run with, set down for a moment while it looks and takes a better
## hold, and walked the last of the way. Speed is always built up and shed,
## never set, but for the moment its spring hits you.
##
## Pure: holds no scene references.

enum Beat { THROWN, HEAVE, REST, RUN, HALT, LOOK, ARRIVE, DONE }

var settings: HaulSettings
var beat: Beat = Beat.THROWN
## How long this beat has gone on, s.
var beat_seconds: float = 0.0
## How far you have come, and how far it is, m.
var covered: float = 0.0
var total: float
## m/s.
var speed: float
## Whether it has already stopped to look at you.
var has_looked: bool = false

var _heaves_left: int


func _init(haul_settings: HaulSettings, distance: float) -> void:
	settings = haul_settings
	total = distance
	speed = settings.yank_speed
	_heaves_left = settings.heaves


## Moves on by `delta` s. `swing` is where the fetcher is in its step, -1 to
## 1. Returns whether a new beat began.
func step(delta: float, swing: float) -> bool:
	var before: Beat = beat
	beat_seconds += delta
	var target: float = _target_speed()
	var rate: float = settings.drag_braking
	if target > speed:
		var heaving: bool = beat == Beat.HEAVE
		rate = settings.heave_acceleration if heaving else settings.run_acceleration
	speed = move_toward(speed, target, rate * delta)
	var pull: float = 1.0
	if beat == Beat.RUN or beat == Beat.ARRIVE:
		pull += settings.pull_swing * clampf(swing, -1.0, 1.0)
	covered = minf(covered + speed * pull * delta, total)
	_move_on()
	if beat != before:
		beat_seconds = 0.0
	return beat != before


## Whether its jaws are closed on the coat.
func is_held() -> bool:
	return beat != Beat.LOOK and beat != Beat.DONE


func left() -> float:
	return maxf(total - covered, 0.0)


func _target_speed() -> float:
	match beat:
		Beat.HEAVE:
			return settings.heave_speed
		Beat.RUN:
			return settings.run_speed
		Beat.ARRIVE:
			# As fast as can still be stopped in what is left.
			var stoppable: float = sqrt(2.0 * settings.drag_braking * 0.4 * left())
			return minf(settings.arrive_speed, stoppable + 0.05)
	return 0.0


func _move_on() -> void:
	match beat:
		Beat.THROWN:
			if speed <= 0.0 and beat_seconds >= settings.fall_seconds + settings.heave_rest:
				beat = _heave_or_run()
		Beat.HEAVE:
			if beat_seconds >= settings.heave_seconds:
				_heaves_left -= 1
				beat = Beat.REST if _heaves_left > 0 else Beat.RUN
		Beat.REST:
			if beat_seconds >= settings.heave_rest and speed <= 0.0:
				beat = Beat.HEAVE
		Beat.RUN:
			if not has_looked and covered >= total * settings.regrip_share:
				has_looked = true
				beat = Beat.HALT
		Beat.HALT:
			if speed <= 0.0:
				beat = Beat.LOOK
		Beat.LOOK:
			if beat_seconds >= settings.regrip_seconds:
				_heaves_left = 1
				beat = Beat.HEAVE
	if beat != Beat.DONE and beat != Beat.ARRIVE and left() <= settings.arrive_distance:
		beat = Beat.ARRIVE
	if left() <= 0.01:
		beat = Beat.DONE
		speed = 0.0


func _heave_or_run() -> Beat:
	return Beat.HEAVE if _heaves_left > 0 else Beat.RUN
