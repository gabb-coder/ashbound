class_name DigPlaces
extends RefCounted
## Where round a wall that rang there is room to dig, on the host: the
## upright WORLD surface nearest the ground beside it, and along it places
## DigSettings.spacing apart that have that wall in front of them and ground
## to stand on under them; and where that wall is full, round the corner at
## either end of it. A place it could only get to through a packmate at work
## is left for when there is no other. What rang overhead rang in the whole building: then it
## is the wall on the animal's own side. Points are canonical, directions
## across the ground.

const RING: int = 16
## It feels for the end of a wall this far on at a time, m.
const CORNER_STEP: float = 0.5


## A wall: a point of it, and the way it faces, a flat unit vector.
class Wall:
	extends RefCounted
	var at: Vector3
	var out: Vector3

	func _init(point: Vector3, facing: Vector3) -> void:
		at = point
		out = facing


## The free place to dig nearest `lure` for `brain`'s monster: where its root
## stands; INF when nothing there is a wall, or every place is taken.
static func pick(brain: MonsterBrain, lure: Vector3) -> Vector3:
	var settings: DigSettings = brain.archetype.dig
	var beside: Vector3 = brain.steering.ground_point(lure)
	if beside.is_finite() and lure.y - beside.y > settings.overhead:
		var to_it: Vector3 = brain.position - lure
		to_it.y = 0.0
		beside = brain.steering.ground_point(lure + to_it.limit_length(settings.overhead_aside))
	if not beside.is_finite():
		return Vector3.INF
	var wall: Wall = wall_near(brain.steering, settings, beside)
	if wall == null:
		return Vector3.INF
	var walls: Array[Wall] = [wall]
	for side: float in [1.0, -1.0]:
		var next: Wall = _round_corner(brain.steering, settings, wall, side)
		if next != null:
			walls.append(next)
	var barred: Vector3 = Vector3.INF
	for one: Wall in walls:
		for place: Vector3 in _free_along(brain, settings, one):
			if _has_clear_way(brain, settings, place):
				return place
			if not barred.is_finite():
				barred = place
	return barred


## The free places along `wall`, the nearest to the point of it that is given
## first.
static func _free_along(
	brain: MonsterBrain, settings: DigSettings, wall: Wall
) -> PackedVector3Array:
	var along: Vector3 = wall.out.cross(Vector3.UP)
	# Every packmate counts its places from the same points of the wall,
	# wherever it takes the ring to have come from.
	var off_lattice: float = wrapf(wall.at.dot(along), -settings.spacing * 0.5, settings.spacing * 0.5)
	var from: Wall = Wall.new(wall.at - along * off_lattice, wall.out)
	var free: PackedVector3Array = PackedVector3Array()
	for step: int in settings.places_a_side * 2 + 1:
		var aside: float = ceilf(step * 0.5) * (1.0 if step % 2 == 1 else -1.0)
		var stand: Vector3 = _place(brain.steering, settings, from, along * aside * settings.spacing)
		if stand.is_finite() and not _is_taken(brain, settings, stand):
			free.append(stand)
	return free


## The upright surface nearest `ground`, seen all round from just above it;
## null when there is none within wall_reach.
static func wall_near(
	steering: MonsterSteering, settings: DigSettings, ground: Vector3
) -> Wall:
	var best: Wall = null
	for index: int in RING:
		var bearing: float = TAU * index / RING
		var way: Vector3 = Vector3(sin(bearing), 0.0, cos(bearing))
		var found: Wall = _wall_towards(steering, settings, ground, way, settings.wall_reach)
		if found != null and (best == null or _off(ground, found.at) < _off(ground, best.at)):
			best = found
	if best == null:
		return null
	# Square on: the nearest point of the plane, not of the ring.
	var square: Wall = _wall_towards(steering, settings, ground, -best.out, settings.wall_reach)
	return square if square != null else best


## The wall that meets `wall` at its end on `side` (1: along its out × up, -1:
## the other way), at the point of it nearest the corner where one can dig;
## null when it ends in none.
static func _round_corner(
	steering: MonsterSteering, settings: DigSettings, wall: Wall, side: float
) -> Wall:
	var along: Vector3 = wall.out.cross(Vector3.UP) * side
	var beside: Vector3 = Vector3(wall.at.x, wall.at.y - settings.probe_height, wall.at.z)
	for step: int in ceili(settings.places_a_side * settings.spacing / CORNER_STEP):
		var at: Vector3 = beside + along * (step + 1) * CORNER_STEP
		var ahead: Vector3 = at + wall.out * settings.stand_off
		if _wall_towards(steering, settings, ahead, -wall.out, settings.stand_off * 2.0) != null:
			continue
		# Past the end: back towards it from the side, behind this wall's face.
		var deep: Vector3 = at + along * settings.stand_off - wall.out * settings.corner_depth
		return _wall_towards(steering, settings, deep, -along, settings.wall_reach)
	return null


static func _place(
	steering: MonsterSteering, settings: DigSettings, wall: Wall, aside: Vector3
) -> Vector3:
	var wanted: Vector3 = wall.at + aside + wall.out * settings.stand_off
	var ground: Vector3 = steering.ground_point(wanted)
	if not ground.is_finite() or _off(ground, wanted) > settings.ground_slack:
		return Vector3.INF
	var ahead: Wall = _wall_towards(
		steering, settings, ground, -wall.out, settings.stand_off + settings.ground_slack * 2.0
	)
	var same: bool = ahead != null and ahead.out.dot(wall.out) > 0.95
	return ground if same else Vector3.INF


## Whether a packmate digs there, or is on its way to: its state's param is
## where it will stand, then the wall in front of it.
static func _is_taken(brain: MonsterBrain, settings: DigSettings, stand: Vector3) -> bool:
	for other: Monster in brain.packmates():
		if other == brain.monster or other.state != MonsterStateId.Id.DIG:
			continue
		if _off(other.state_param, stand) < settings.spacing * 0.9:
			return true
	return false


## Whether its way to `stand` keeps clear of every packmate that digs, or
## will by the time it is there.
static func _has_clear_way(brain: MonsterBrain, settings: DigSettings, stand: Vector3) -> bool:
	var way: PackedVector3Array = brain.steering.find_way(stand)
	for other: Monster in brain.packmates():
		if other == brain.monster or other.state != MonsterStateId.Id.DIG:
			continue
		var is_going: bool = other.state_aux == MonsterStateId.DIG_GOING
		var at: Vector3 = other.state_param if is_going else other.get_world_position()
		for index: int in range(1, way.size()):
			var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(at, way[index - 1], way[index])
			if _off(nearest, at) < settings.shoulder_room:
				return false
	return true


static func _wall_towards(
	steering: MonsterSteering, settings: DigSettings, ground: Vector3, way: Vector3, reach: float
) -> Wall:
	var hit: Dictionary = steering.first_hit(
		ground + Vector3.UP * settings.probe_height,
		ground + Vector3.UP * settings.probe_height + way * reach
	)
	if hit.is_empty():
		return null
	var normal: Vector3 = hit.normal
	if absf(normal.y) > sin(deg_to_rad(settings.most_lean)):
		return null
	return Wall.new(WorldOrigin.to_world(hit.position), Vector3(normal.x, 0.0, normal.z).normalized())


static func _off(from: Vector3, to: Vector3) -> float:
	return Vector2(to.x - from.x, to.z - from.z).length()
