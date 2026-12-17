class_name HitReaction
extends RefCounted
## Works out how a figure rocks when hits land on it: knocked the way the
## round was going, in proportion to the damage and the zone, then settling
## back upright. Holds no scene references; the figure asks it for a tilt
## each frame.

## Tilt and speed below which the figure counts as upright again, degrees
## and degrees per second.
const SETTLED_TILT: float = 0.02
const SETTLED_SPEED: float = 0.5

var _settings: HitReactionSettings
## Tilt away from a hit from the front (about the figure's X axis) and from
## the side (about its Z axis).
var _pitch: DampedSpring
var _roll: DampedSpring
var _hold: float = 0.0
var _staggered: bool = false


func _init(settings: HitReactionSettings) -> void:
	_settings = settings
	_pitch = DampedSpring.new(settings.frequency)
	_roll = DampedSpring.new(settings.frequency)


## A hit for `amount` damage landed on `zone`. `direction` is the way the
## round was travelling, in the figure's own space.
func hit(amount: float, zone: StringName, direction: Vector3) -> void:
	var flat: Vector2 = Vector2(direction.x, direction.z)
	if amount <= 0.0 or flat.is_zero_approx():
		return
	flat = flat.normalized()
	var staggers: bool = amount >= _settings.stagger_damage
	var push: float = push_for(amount, zone)
	# Turning about +X tips the top towards +Z; about +Z, towards -X.
	var knock: Vector2 = Vector2(flat.y, -flat.x) * push
	_pitch.push(knock.x)
	_roll.push(knock.y)
	_pitch.value += knock.x * _settings.jolt_seconds
	_roll.value += knock.y * _settings.jolt_seconds
	_staggered = _staggered or staggers
	var hold: float = _settings.stagger_hold_seconds if staggers else _settings.hold_seconds
	_hold = maxf(_hold, hold)
	var frequency: float = _settings.stagger_frequency if _staggered else _settings.frequency
	_pitch.frequency = frequency
	_roll.frequency = frequency


## Speed a hit knocks the figure at, degrees per second.
func push_for(amount: float, zone: StringName) -> float:
	var push: float = amount * _settings.push_per_damage * _settings.zone_scale.get(zone, 1.0)
	return minf(push, _settings.max_push)


## Advances by `delta` seconds. Returns the tilt in degrees: x about the
## figure's X axis, y about its Z axis.
func step(delta: float) -> Vector2:
	var moving: float = maxf(delta - _hold, 0.0)
	_hold = maxf(_hold - delta, 0.0)
	if moving > 0.0:
		_pitch.step(moving)
		_roll.step(moving)
	if is_settled():
		_pitch.reset()
		_roll.reset()
		_staggered = false
	return Vector2(_pitch.value, _roll.value)


func is_staggered() -> bool:
	return _staggered


## Whether the figure is upright and still.
func is_settled() -> bool:
	return (
		_hold <= 0.0
		and absf(_pitch.value) < SETTLED_TILT
		and absf(_roll.value) < SETTLED_TILT
		and absf(_pitch.velocity) < SETTLED_SPEED
		and absf(_roll.velocity) < SETTLED_SPEED
	)
