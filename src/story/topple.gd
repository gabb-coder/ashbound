class_name Topple
extends RefCounted
## How a thing on a foot falls over its edge and is hauled up again: a rod
## tipping about one end, faster the further over it is, that bounces a
## little where it lands. Pure; the angle is in radians, 0 standing. The
## same at any frame rate.

enum State { STANDING, FALLING, LYING, RISING, HELD }

## The longest step taken at once, s.
const STEP: float = 1.0 / 240.0
## Landing slower than this it lies still, radians/s.
const SETTLED_SPEED: float = 0.3

var state: State = State.STANDING
var angle: float = 0.0
## How far over it lies when it is down, radians.
var lying: float = 0.0

var _feel: StoryFeel
var _speed: float = 0.0
var _rose_from: float = 0.0
var _risen: float = 0.0
var _has_landed: bool = false


func _init(feel: StoryFeel) -> void:
	_feel = feel
	lying = deg_to_rad(feel.lying_degrees)


## Knocked over, from wherever it is.
func fall() -> void:
	if state == State.LYING:
		return
	state = State.FALLING
	_speed = deg_to_rad(_feel.fall_push)
	_has_landed = false


## Hauled up, from wherever it is.
func rise() -> void:
	if state == State.STANDING:
		return
	state = State.RISING
	_rose_from = angle
	_risen = 0.0


## In somebody's hands, `held_at` radians over. Let go of, it needs to
## fall() or rise().
func hold(held_at: float) -> void:
	state = State.HELD
	angle = held_at


## There at once: found lying, or standing.
func put(down: bool) -> void:
	state = State.LYING if down else State.STANDING
	angle = lying if down else 0.0


func is_moving() -> bool:
	return state == State.FALLING or state == State.RISING


## Goes on by `delta` s. Returns whether it struck the ground in that time,
## the first time since it was knocked over.
func step(delta: float) -> bool:
	var struck: bool = false
	var left: float = delta
	while left > 0.0 and is_moving():
		var now: float = minf(left, STEP)
		left -= now
		if state == State.RISING:
			_step_up(now)
		elif _step_down(now) and not _has_landed:
			_has_landed = true
			struck = true
	return struck


func _step_up(delta: float) -> void:
	_risen += delta
	var share: float = clampf(_risen / _feel.haul_up_seconds, 0.0, 1.0)
	angle = _rose_from * (1.0 - smoothstep(0.0, 1.0, share))
	if share >= 1.0:
		put(false)


## Returns whether it met the ground.
func _step_down(delta: float) -> bool:
	_speed += _feel.fall_gravity * sin(angle) * delta
	angle += _speed * delta
	if angle < lying:
		return false
	angle = lying
	_speed *= -_feel.bounce
	if absf(_speed) < SETTLED_SPEED:
		put(true)
	return true
