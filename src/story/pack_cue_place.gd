class_name PackCuePlace
extends RefCounted
## Finds where a called animal comes in: on ground it can walk from to what
## it heard, `nearest` to `furthest` m from that, where nobody can see it and
## nobody is within `clear_of_players` m, and of those places the one nearest
## its den, so that a pack comes from its own side. With no such place, the
## one furthest from every player: a hidden one if there is any.
##
## Pure: the ground, the way over it and the eyes are Callables. Points are
## canonical.

var settings: PackCueSettings

## Takes a point, returns the nearest one of the ground, not finite for none.
var _ground: Callable
## Takes two points, returns the way between them, empty for none.
var _way: Callable
## Takes two points, returns whether anything stands between them.
var _is_blocked: Callable


func _init(
	with_settings: PackCueSettings, ground: Callable, way: Callable, is_blocked: Callable
) -> void:
	settings = with_settings
	_ground = ground
	_way = way
	_is_blocked = is_blocked


## Where an animal that heard something at `ring` comes in, near `den` if it
## can be, clear of the animals at `taken`, with players' eyes at `eyes`; not
## finite when there is no way to `ring` from anywhere.
func find(
	ring: Vector3, den: Vector3, taken: PackedVector3Array, eyes: PackedVector3Array
) -> Vector3:
	var goal: Vector3 = _ground.call(ring)
	var hidden: Array[Vector3] = []
	var open: Array[Vector3] = []
	for wish: Vector3 in _wishes(ring, den):
		var place: Vector3 = _ground.call(wish)
		if not _is_usable(place, wish, taken):
			continue
		if is_seen(place, ring, eyes):
			open.append(place)
		elif _nearest_eye(place, eyes) < settings.clear_of_players:
			hidden.append(place)
		elif _leads_to(place, goal):
			return place
	var further: Callable = func(a: Vector3, b: Vector3) -> bool:
		return _nearest_eye(a, eyes) > _nearest_eye(b, eyes)
	hidden.sort_custom(further)
	open.sort_custom(further)
	for place: Vector3 in hidden + open:
		if _leads_to(place, goal):
			return place
	return Vector3.INF


## Whether any of `eyes` sees any of an animal standing at `place` and facing
## `towards`: its back, its belly, its nose or its tail.
func is_seen(place: Vector3, towards: Vector3, eyes: PackedVector3Array) -> bool:
	var ahead: Vector3 = Vector3(towards.x - place.x, 0.0, towards.z - place.z).normalized()
	var length: Vector3 = ahead * settings.body_half_length
	var middle: Vector3 = Vector3.UP * settings.body_height
	var parts: Array[Vector3] = [
		middle, middle * 0.4, middle * 0.75 + length, middle * 0.75 - length,
	]
	for eye: Vector3 in eyes:
		for part: Vector3 in parts:
			if not _is_blocked.call(eye, place + part):
				return true
	return false


## How far `place` is from the nearest of `eyes`, m; INF with none.
static func _nearest_eye(place: Vector3, eyes: PackedVector3Array) -> float:
	var nearest: float = INF
	for eye: Vector3 in eyes:
		nearest = minf(nearest, eye.distance_to(place))
	return nearest


## Points try_spacing apart all round `ring`, nearest to `den` first.
func _wishes(ring: Vector3, den: Vector3) -> Array[Vector3]:
	var wishes: Array[Vector3] = []
	var across: int = ceili(settings.furthest / settings.try_spacing)
	for x: int in range(-across, across + 1):
		for z: int in range(-across, across + 1):
			var out: Vector3 = Vector3(x, 0.0, z) * settings.try_spacing
			if out.length() >= settings.nearest and out.length() <= settings.furthest:
				wishes.append(ring + out)
	wishes.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(den) < b.distance_squared_to(den))
	return wishes


func _is_usable(place: Vector3, wish: Vector3, taken: PackedVector3Array) -> bool:
	if not place.is_finite():
		return false
	if Vector2(place.x - wish.x, place.z - wish.z).length() > settings.ground_leeway:
		return false
	for other: Vector3 in taken:
		if place.distance_to(other) < settings.apart:
			return false
	return true


func _leads_to(place: Vector3, goal: Vector3) -> bool:
	var way: PackedVector3Array = _way.call(place, goal)
	return not way.is_empty() and way[-1].distance_to(goal) <= settings.way_end_leeway
