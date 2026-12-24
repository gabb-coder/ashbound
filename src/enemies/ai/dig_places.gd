class_name DigPlaces
extends RefCounted
## Where round a wall that rang there is room to dig, on the host: the
## upright WORLD surface nearest the ground beside it, and along it places
## DigSettings.spacing apart that have that wall in front of them and ground
## to stand on under them. Points are canonical, directions across the
## ground.

const RING: int = 16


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
	if not beside.is_finite():
		return Vector3.INF
	var wall: Wall = wall_near(brain.steering, settings, beside)
	if wall == null:
		return Vector3.INF
	var along: Vector3 = wall.out.cross(Vector3.UP)
	# Every packmate counts its places from the same points of the wall,
	# wherever it takes the ring to have come from.
	var off_lattice: float = wrapf(wall.at.dot(along), -settings.spacing * 0.5, settings.spacing * 0.5)
	wall.at -= along * off_lattice
	for step: int in settings.places_a_side * 2 + 1:
		var aside: float = ceilf(step * 0.5) * (1.0 if step % 2 == 1 else -1.0)
		var stand: Vector3 = _place(brain.steering, settings, wall, along * aside * settings.spacing)
		if stand.is_finite() and not _is_taken(brain, settings, stand):
			return stand
	return Vector3.INF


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
