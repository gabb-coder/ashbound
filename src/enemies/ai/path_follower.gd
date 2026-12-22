class_name PathFollower
extends RefCounted
## Leads a monster along a way over the baked ground to a goal, across the
## ground plane only: towards the next corner of its path, passing over
## corners within corner_advance and any it was carried past along the leg
## that led there (a turn too fast to make tight), slowing within
## slow_down_distance of the
## path's end, never faster than it can brake to a stop there, and wanting
## no speed once within arrive_distance of it. The monster's motor does the
## accelerating, braking and turning.
##
## A new way is asked for when the goal has moved more than repath_goal_move
## since the last one was found, and otherwise once in every repath_interval,
## at a point in that interval set by `phase` so that packmates spread their
## queries over the ticks.
##
## Pure: the way comes from `find_path` (a Callable taking two canonical
## points and returning the canonical corners between them, as
## NavBaker.find_path does). Points are canonical metres, times session
## seconds, speeds m/s.

var archetype: MonsterArchetype
## The goal it heads for, canonical; INF for none.
var goal: Vector3 = Vector3.INF
## The way there, canonical corners from the start to the goal's nearest
## point on the ground; empty when there is none.
var path: PackedVector3Array = PackedVector3Array()
## Ways asked for so far, for tests and the cost probe.
var paths_found: int = 0

var _find_path: Callable
var _phase: float = 0.0
var _corner: int = 0
## The goal the path was found for, and the repath interval it was found in.
var _path_goal: Vector3 = Vector3.INF
var _interval: int = 0


func _init(monster_archetype: MonsterArchetype, find_path: Callable, phase: float = 0.0) -> void:
	archetype = monster_archetype
	_find_path = find_path
	_phase = fposmod(phase, 1.0)


## Heads for `target` (canonical; INF to stop) from `from` (canonical feet)
## at `now`, asking for a new way when one is due.
func aim(target: Vector3, from: Vector3, now: float) -> void:
	goal = target
	if not target.is_finite():
		path = PackedVector3Array()
		_path_goal = Vector3.INF
		return
	var interval: int = floori(now / maxf(archetype.repath_interval, 0.001) + _phase)
	var moved: bool = not _path_goal.is_finite()
	if not moved:
		moved = _flat_length(target - _path_goal) > archetype.repath_goal_move
	if moved or interval != _interval:
		path = _find_path.call(from, target)
		paths_found += 1
		_corner = 0
		_path_goal = target
		_interval = interval


## Whether it has a way to the goal.
func has_way() -> bool:
	return path.size() > 0


## Whether `from` (canonical feet) is within arrive_distance of the way's end.
func arrived(from: Vector3) -> bool:
	return has_way() and _left(from) <= archetype.arrive_distance


## The velocity it wants at `from` (canonical feet) to go on along the way
## at up to `speed`, across the ground; zero once arrived or with no way.
func velocity(from: Vector3, speed: float) -> Vector3:
	if not has_way():
		return Vector3.ZERO
	while _corner < path.size() - 1 and _passed(from, _corner):
		_corner += 1
	var left: float = _left(from)
	var toward: Vector3 = path[_corner] - from
	toward.y = 0.0
	if left <= archetype.arrive_distance or toward.is_zero_approx():
		return Vector3.ZERO
	var pace: float = speed * clampf(left / maxf(archetype.slow_down_distance, 0.001), 0.0, 1.0)
	pace = minf(pace, sqrt(2.0 * archetype.braking * (left - archetype.arrive_distance)))
	return toward.normalized() * pace


## Whether corner `index` is done with at `from`: within corner_advance of
## it, or carried past it along the leg that led there (a turn too fast to
## make tight), so it does not turn back for it.
func _passed(from: Vector3, index: int) -> bool:
	var corner: Vector3 = path[index]
	if _flat_length(corner - from) <= archetype.corner_advance:
		return true
	if index == 0:
		return false
	var beyond: Vector3 = from - corner
	var leg: Vector3 = corner - path[index - 1]
	return beyond.x * leg.x + beyond.z * leg.z > 0.0


## How far along the way is still to go from `from`, across the ground, m.
func _left(from: Vector3) -> float:
	var left: float = _flat_length(path[_corner] - from)
	for index: int in range(_corner + 1, path.size()):
		left += _flat_length(path[index] - path[index - 1])
	return left


static func _flat_length(vector: Vector3) -> float:
	return Vector2(vector.x, vector.z).length()
