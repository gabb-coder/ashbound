class_name Ballistics
extends RefCounted
## The flight of one round: where it is at any time after it left the barrel.
##
## The path depends only on the launch direction and the weapon's data, and
## is worked out in fixed steps of time, so every peer gets exactly the same
## path whatever its frame rate. Positions are offsets from where the round
## was fired, in metres.

## Length of one step of flight, s.
const STEP_SECONDS: float = 1.0 / 60.0
## A round still flying after this long is spent, whatever distance it
## covered, s.
const MAX_FLIGHT_SECONDS: float = 5.0

var _gravity: Vector3
var _drag: float
var _max_range: float
## Offset, velocity and distance flown at the start of each step.
var _offsets: PackedVector3Array = PackedVector3Array()
var _velocities: PackedVector3Array = PackedVector3Array()
var _flown: PackedFloat32Array = PackedFloat32Array()
## When the round is spent, s; negative until the path has been worked out
## that far.
var _end_time: float = -1.0


## `direction` is the way the barrel points: a unit vector.
func _init(direction: Vector3, weapon: WeaponData) -> void:
	_gravity = Vector3.DOWN * weapon.gravity
	_drag = weapon.drag
	_max_range = weapon.max_range
	_offsets.append(Vector3.ZERO)
	_velocities.append(direction * weapon.muzzle_velocity)
	_flown.append(0.0)


## How far above the line of sight the barrel points, radians, so that the
## round comes back down onto that line at the weapon's zero range.
static func zero_angle(weapon: WeaponData) -> float:
	if weapon.zero_range <= 0.0:
		return 0.0
	var level: Ballistics = Ballistics.new(Vector3.FORWARD, weapon)
	var before: Vector3 = Vector3.ZERO
	var after: Vector3 = Vector3.ZERO
	var time: float = 0.0
	while -after.z < weapon.zero_range:
		if level.is_spent(time):
			return 0.0
		time += STEP_SECONDS
		before = after
		after = level.offset_at(time)
	var at_zero: Vector3 = before.lerp(after, inverse_lerp(-before.z, -after.z, weapon.zero_range))
	return atan2(-at_zero.y, weapon.zero_range)


## The way the barrel points when the sights are on `aim`.
static func launch_direction(aim: Vector3, weapon: WeaponData) -> Vector3:
	var axis: Vector3 = aim.cross(Vector3.UP)
	if axis.is_zero_approx():
		return aim
	return aim.rotated(axis.normalized(), zero_angle(weapon))


## Where the round is `time` seconds after firing. It stays where it was
## spent after that.
func offset_at(time: float) -> Vector3:
	var index: int = _step_for(time)
	var into: float = _flight_time(time) / STEP_SECONDS - index
	return _offsets[index].lerp(_offsets[index + 1], into)


func velocity_at(time: float) -> Vector3:
	var index: int = _step_for(time)
	var into: float = _flight_time(time) / STEP_SECONDS - index
	return _velocities[index].lerp(_velocities[index + 1], into)


## Whether the round has flown its full range by `time`.
func is_spent(time: float) -> bool:
	_extend(floori(maxf(time, 0.0) / STEP_SECONDS) + 1)
	return _end_time >= 0.0 and time >= _end_time


## When the round is spent, s after firing.
func get_end_time() -> float:
	while _end_time < 0.0:
		_extend(_offsets.size() + 1)
	return _end_time


## The straight pieces the round flies along from `from_time` to `to_time`,
## as the points between them: at least two.
func path_between(from_time: float, to_time: float) -> PackedVector3Array:
	var end: Vector3 = offset_at(to_time)
	var points: PackedVector3Array = PackedVector3Array([offset_at(from_time)])
	var last: float = _flight_time(to_time)
	var step: int = floori(_flight_time(from_time) / STEP_SECONDS) + 1
	while step * STEP_SECONDS < last:
		points.append(_offsets[step])
		step += 1
	points.append(end)
	return points


## `time` held within the flight.
func _flight_time(time: float) -> float:
	var held: float = maxf(time, 0.0)
	return minf(held, _end_time) if _end_time >= 0.0 else held


## The step `time` falls in, with the path worked out to the end of it.
func _step_for(time: float) -> int:
	_extend(floori(maxf(time, 0.0) / STEP_SECONDS) + 1)
	return mini(floori(_flight_time(time) / STEP_SECONDS), _offsets.size() - 2)


## Works the path out up to step `index`, or to where the round is spent.
func _extend(index: int) -> void:
	while _offsets.size() <= index and _end_time < 0.0:
		var last: int = _offsets.size() - 1
		var velocity: Vector3 = _velocities[last]
		var pull: Vector3 = _gravity - velocity * (_drag * velocity.length())
		var next_velocity: Vector3 = velocity + pull * STEP_SECONDS
		var moved: Vector3 = (velocity + next_velocity) * (0.5 * STEP_SECONDS)
		_offsets.append(_offsets[last] + moved)
		_velocities.append(next_velocity)
		_flown.append(_flown[last] + moved.length())
		var time: float = last * STEP_SECONDS
		if _flown[last + 1] >= _max_range:
			var share: float = (_max_range - _flown[last]) / maxf(moved.length(), 0.000001)
			_end_time = time + share * STEP_SECONDS
		elif time + STEP_SECONDS >= MAX_FLIGHT_SECONDS:
			_end_time = time + STEP_SECONDS
