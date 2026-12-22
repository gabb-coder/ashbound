class_name MonsterMotor
extends RefCounted
## Turns where a monster wants to go and face into how it moves over the
## ground, one physics step at a time. Speed is built at the archetype's
## `acceleration` and shed at its `braking`, never set. The body turns at
## `turn_rate_slow`, or the slower `turn_rate_fast` once it is moving faster
## than `fast_turn_speed`, and the travel it builds never points more than
## `max_side_slip` away from where it faces: a quadruped cannot strafe, so to
## go somewhere else it has to turn there. (A shove from outside is braked
## away, not snapped into line.) Also the strike's lunge, a sine speed
## profile from rest to rest.
##
## Holds no scene references. Speeds are m/s, times seconds and yaws radians
## in Godot's sense (0 faces −Z, positive turns left). Only the ground plane
## is handled: the body adds gravity and keeps its own vertical speed.

## Longest slice a step is advanced in, s. Turning, the speed it depends on
## and the slip limit feed each other, so a long step is cut into slices this
## short or shorter; how the motion turns out then barely depends on the
## tick rate.
const MAX_SLICE_SECONDS: float = 1.0 / 240.0

var archetype: MonsterArchetype
## Where the body faces, yaw in radians, −PI to PI. The body copies it to its
## rotation each step; set it when the body is placed or turned some other
## way.
var facing: float = 0.0


func _init(monster_archetype: MonsterArchetype, start_facing: float = 0.0) -> void:
	archetype = monster_archetype
	facing = wrapf(start_facing, -PI, PI)


## Returns the horizontal velocity at the end of a step of `delta` s, from the
## body's `velocity` (only x and z are read; y comes back 0), and turns
## `facing` on the way. `desired_velocity` is where and how fast it wants to
## go (y ignored), `desired_facing` the yaw it wants to face. A turn rate
## below the archetype's can be imposed with `turn_rate_cap`, degrees per
## second: RECOVER skids round at `recover_turn_rate`.
func step(
	velocity: Vector3, desired_velocity: Vector3, desired_facing: float, delta: float,
	turn_rate_cap: float = INF
) -> Vector3:
	var current: Vector3 = _flat(velocity) if velocity.is_finite() else Vector3.ZERO
	if not is_finite(delta) or delta <= 0.0:
		return current
	var wish: Vector3 = _flat(desired_velocity) if desired_velocity.is_finite() else Vector3.ZERO
	var aim: float = desired_facing if is_finite(desired_facing) else facing
	var cap: float = maxf(turn_rate_cap, 0.0) if not is_nan(turn_rate_cap) else INF
	var slices: int = ceili(delta / MAX_SLICE_SECONDS)
	var slice: float = delta / slices
	for _slice: int in slices:
		current = _advance(current, wish, aim, slice, cap)
	return current


## The unit vector a yaw faces along, on the ground plane.
static func forward_of(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## The yaw that faces along `direction` (only x and z are read).
static func yaw_of(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)


## The strike's speed along its locked direction `t` s into the strike, m/s:
## a sine from rest at 0 to rest at the attack's `travel_seconds`, peaking at
## π·d / 2T halfway. Its push-off, π²·d / 2T², is the strongest acceleration.
static func lunge_velocity(attack: MonsterAttack, t: float) -> float:
	return sine_speed(attack.travel_distance, attack.travel_seconds, t)


## How far the strike has carried the body `t` s in, m: all of the attack's
## `travel_distance` once its `travel_seconds` are up.
static func lunge_distance(attack: MonsterAttack, t: float) -> float:
	return sine_distance(attack.travel_distance, attack.travel_seconds, t)


## The speed that carries the body exactly as far as the strike goes between
## `t` and `t + delta`, m/s. Moving at it each tick lands the lunge on the
## same ground at any tick rate.
static func lunge_step_speed(attack: MonsterAttack, t: float, delta: float) -> float:
	return sine_step_speed(attack.travel_distance, attack.travel_seconds, t, delta)


## Speed `t` s into a move of `distance` m over `duration` s that starts and
## ends at rest with a sine speed profile, m/s.
static func sine_speed(distance: float, duration: float, t: float) -> float:
	if duration <= 0.0 or t <= 0.0 or t >= duration:
		return 0.0
	return PI * distance / (2.0 * duration) * sin(PI * t / duration)


## Ground covered `t` s into the same move, m.
static func sine_distance(distance: float, duration: float, t: float) -> float:
	if t <= 0.0:
		return 0.0
	if duration <= 0.0 or t >= duration:
		return distance
	return distance * (1.0 - cos(PI * t / duration)) / 2.0


## The speed covering exactly the ground the same move covers between `t` and
## `t + delta`, m/s.
static func sine_step_speed(distance: float, duration: float, t: float, delta: float) -> float:
	if delta <= 0.0:
		return sine_speed(distance, duration, t)
	var covered: float = (
		sine_distance(distance, duration, t + delta) - sine_distance(distance, duration, t)
	)
	return covered / delta


## One slice: turn the body, then move the velocity towards the wish as far
## as the body can face it, then carry the travel round with the body.
func _advance(
	velocity: Vector3, wish: Vector3, aim: float, slice: float, cap: float
) -> Vector3:
	var fast: bool = velocity.length() > archetype.fast_turn_speed
	var rate: float = minf(archetype.turn_rate_fast if fast else archetype.turn_rate_slow, cap)
	var most: float = deg_to_rad(rate) * slice
	var turn: float = clampf(angle_difference(facing, aim), -most, most)
	facing = wrapf(facing + turn, -PI, PI)

	var target: Vector3 = _within_slip(wish)
	var speeding_up: bool = target.length_squared() > velocity.length_squared()
	var change: float = archetype.acceleration if speeding_up else archetype.braking
	var moved: Vector3 = velocity.move_toward(target, change * slice)
	return _carried_round(moved, absf(turn))


## The part of `wish` the body can travel along as it faces now: all of it
## inside the slip limit; beyond, its share along the limit's edge, down to
## nothing for a wish behind.
func _within_slip(wish: Vector3) -> Vector3:
	if wish.is_zero_approx():
		return Vector3.ZERO
	var forward: Vector3 = forward_of(facing)
	var limit: float = deg_to_rad(archetype.max_side_slip)
	var off: float = forward.signed_angle_to(wish, Vector3.UP)
	if absf(off) <= limit:
		return wish
	var edge: Vector3 = forward.rotated(Vector3.UP, signf(off) * limit)
	return edge * maxf(wish.dot(edge), 0.0)


## Travel left outside the slip limit by the body's turn is swung back in, at
## most as far as the body turned (`turn`, radians), keeping its speed: the
## feet carry the momentum round. Travel from outside the motor (a shove)
## is swung no faster than the body turns; braking takes care of the rest.
func _carried_round(velocity: Vector3, turn: float) -> Vector3:
	if velocity.is_zero_approx():
		return velocity
	var forward: Vector3 = forward_of(facing)
	var limit: float = deg_to_rad(archetype.max_side_slip)
	var off: float = forward.signed_angle_to(velocity, Vector3.UP)
	var excess: float = absf(off) - limit
	if excess <= 0.0:
		return velocity
	return velocity.rotated(Vector3.UP, -signf(off) * minf(excess, turn))


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
