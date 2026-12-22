class_name PackSpawnSettings
extends Resource
## Where a den's pack starts: on the ground around the den, apart from one
## another and from every monster already there. Distances are metres in
## canonical world space. pick() is pure: the ground is asked through a
## Callable, and the same random generator state gives the same points.

## The nearest and furthest a member starts from its den, across the
## ground, m.
@export var min_distance: float = 2.0
@export var max_distance: float = 4.0
## The least distance from a starting point to any other, and to any monster
## already there (a corpse of the last pack too), m: bodies, and the leg rays
## under them, must not meet.
@export var spacing: float = 2.0
## The furthest above or below its den a member may start, m: on the den's
## ground, not on a rock beside it.
@export var max_rise: float = 1.0
## Points tried for one pack before it starts short.
@export var attempts: int = 32


## Up to `count` starting points (canonical) for a pack at `den` (canonical).
## `rng` draws each try's bearing and distance; `closest` (Callable, a
## canonical Vector3 to the ground's nearest point, or a non-finite Vector3
## when there is no ground) puts it on the ground, and it is kept only when
## that point is still min_distance to max_distance across from the den,
## within max_rise of its height and `spacing` from every point kept and
## every point in `taken` (canonical).
func pick(
	den: Vector3, count: int, rng: RandomNumberGenerator, closest: Callable,
	taken: PackedVector3Array = PackedVector3Array(),
) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	for attempt: int in attempts:
		if points.size() >= count:
			break
		var bearing: float = rng.randf() * TAU
		var across: float = rng.randf_range(min_distance, max_distance)
		var wish: Vector3 = den + Vector3(sin(bearing), 0.0, cos(bearing)) * across
		var point: Vector3 = closest.call(wish)
		if _fits(point, den, points) and _fits(point, den, taken):
			points.append(point)
	return points


func _fits(point: Vector3, den: Vector3, others: PackedVector3Array) -> bool:
	if not point.is_finite() or absf(point.y - den.y) > max_rise:
		return false
	var across: float = Vector2(point.x - den.x, point.z - den.z).length()
	if across < min_distance or across > max_distance:
		return false
	for other: Vector3 in others:
		if other.distance_to(point) < spacing:
			return false
	return true
