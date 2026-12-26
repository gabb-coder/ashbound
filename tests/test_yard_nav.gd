extends YardCase
## The ground the animals walk in the yard with everything solid in it: there
## in time, one piece, its ways as short as they have to be, and in and out of
## every building by two ways at least.

## The whole bake may take this many physics frames headless, as in
## test_nav_baker.gd.
const BAKE_FRAME_BUDGET: int = 300
## Boxes that stand on the ground they walk or hang so low that an animal minds
## them. What stands outside the boundary is off that ground.
const MOST_BOXES: int = 360
const MINDED_BELOW: float = 1.2
const BEFORE_WALL: Vector3 = Vector3(0.0, 0.0, -20.0)
const BEHIND_WALL: Vector3 = Vector3(0.0, 0.0, -28.0)
## Where animals come from and have to get to besides the vents: the crowded
## smoke's dens, the watch by the arch, the start of Chapter 1, the wake spots,
## and the ways out.
const REACHED: Array[Vector3] = [
	Vector3(30, 0, -40), Vector3(-30, 0, -40), Vector3(40, 0, -12), Vector3(-40, 0, -12),
	Vector3(0, 0, -60), Vector3(20, 0, -70), Vector3(-20, 0, -70), Vector3(45, 0, -45),
	Vector3(-45, 0, -45), Vector3(0, 0, -30), Vector3(-8, 0, -75), Vector3(-10, 0, 100),
	Vector3(4, 0, 100), Vector3(0, 0, 0), Vector3(14, 0, 0), Vector3(0, 0, 126),
	Vector3(126, 0, 20), Vector3(-126, 0, 0), Vector3(0, 0, -168), Vector3(-110, 0, -165),
	Vector3(100, 0, -165),
]
## A way through a wall: so far from it on either side the way starts, and it
## may be so much longer than straight, m.
const FROM_WALL: float = 1.4
const ROUND_A_POST: float = 1.6
const EXIT_WIDTH: float = 2.0
const EXIT_SILL: float = 0.3


func test_it_is_there_in_time_and_of_few_enough_boxes() -> void:
	assert_true(baker.is_ready())
	assert_lte(bake_frames, BAKE_FRAME_BUDGET, "physics frames")
	var minded: int = 0
	for solid: ScenerySolid in solids():
		var is_inside: bool = SETTINGS.default_bounds.intersects(solid.at * AABB(
			-solid.half, solid.half * 2.0
		))
		minded += 1 if is_inside and span(solid).x < MINDED_BELOW else 0
	gut.p("%d boxes near the ground, baked in %d frames" % [minded, bake_frames])
	assert_gt(minded, 100, "there are solids at all")
	assert_lte(minded, MOST_BOXES)


func test_the_way_round_the_wall_is_as_it_was() -> void:
	assert_between(way_length(BEFORE_WALL, BEHIND_WALL), 18.0, 24.0, "m")


func test_everywhere_is_come_to_from_both_dens() -> void:
	for den: Vector3 in [DEN_EAST, DEN_NORTH]:
		for place: Vector3 in REACHED + VENTS:
			var length: float = way_length(den, place)
			assert_lt(length, 1.5 * den.distance_to(place) + 12.0, "%s to %s" % [den, place])


func test_a_noise_on_a_roof_or_in_a_block_is_looked_for_on_the_ground() -> void:
	for solid: ScenerySolid in solids():
		var top: Vector3 = Vector3(solid.at.origin.x, span(solid).y, solid.at.origin.z)
		var point: Vector3 = baker.closest_point(top)
		assert_lt(way_length(DEN_NORTH, point), INF, "a way to beside %s" % top)


func test_every_building_has_two_ways_out() -> void:
	var buildings: int = 0
	for entry: Resource in PLAN.entries:
		if entry.building == null:
			continue
		buildings += 1
		var ways: int = 0
		for side: int in 4:
			for way: Vector2 in _ways(entry.building, side):
				if _is_open(entry, side, way):
					ways += 1
				else:
					gut.p("%s: shut on side %d at %s" % [entry.resource_name, side, way])
		assert_gte(ways, 2, entry.resource_name)
		assert_lt(way_length(DEN_NORTH, entry.at, 2.5), INF, entry.resource_name)
	assert_eq(buildings, 14)


## From and to, m along `side`, of what is wide enough to be a way out there.
static func _ways(spec: BuildingSpec, side: int) -> Array[Vector2]:
	var length: float = spec.footprint.x if side % 2 == 0 else spec.footprint.y
	if not spec.wall_tops.is_empty() and spec.wall_tops[side].length() < EXIT_SILL:
		return [Vector2(spec.wall_thickness, length - spec.wall_thickness)]
	var ways: Array[Vector2] = []
	for way: BuildingOpening in spec.openings:
		if way.side == side and way.sill <= EXIT_SILL and way.to - way.from >= EXIT_WIDTH:
			ways.append(Vector2(way.from, way.to))
	return ways


func _is_open(entry: Resource, side: int, way: Vector2) -> bool:
	var half: Vector2 = entry.building.footprint * 0.5
	var along: float = (way.x + way.y) * 0.5
	var at: Vector3 = Vector3(along - half.x, 0.0, half.y * (side - 1))
	var out: Vector3 = Vector3(0.0, 0.0, side - 1)
	if side % 2 == 1:
		at = Vector3(half.x * (2 - side), 0.0, along - half.y)
		out = Vector3(2 - side, 0.0, 0.0)
	var frame: Transform3D = entry.frame_on(0.0)
	var inside: Vector3 = frame * (at - out * (FROM_WALL + entry.building.wall_thickness))
	var outside: Vector3 = frame * (at + out * FROM_WALL)
	return way_length(inside, outside) < inside.distance_to(outside) + ROUND_A_POST
