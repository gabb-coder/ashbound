extends GutTest
## Cold Acre's solids (src/world/story/cold_acre_solids.tscn), which its
## looks and the animals' map keep to: each says what it is made of, all of
## them stand on the levelled ground, nothing stands where something of the
## chapter is to be, and an animal can walk wherever the chapter needs it.

const SOLIDS: PackedScene = preload("res://src/world/story/cold_acre_solids.tscn")
const PLACES: ChapterPlaces = preload("res://src/story/content/ch2/places.tres")
const SITES: SiteLayout = preload("res://src/world/sites/story_sites.tres")
const NAV: NavBakeSettings = preload("res://src/world/default_nav_bake.tres")
## The ground is level this far from the farm's middle, m.
const LEVEL_RADIUS: float = 40.0
const HALF: int = 48
## How near the map has to come to a place, m.
const ON_MAP: float = 0.05
## Where the three animals stand, and beaten ones lie (farm frame, x and z).
const SPOTS: Array[Vector2] = [Vector2(-9.5, -7.5), Vector2(-3, -12), Vector2(-3, -1)]
const BEDS: Vector2 = Vector2(-4, -25)
## Along the drag marks, from the coat to the note.
const MARKS: Array[Vector2] = [
	Vector2(-12, -6), Vector2(-4, 2), Vector2(3, 9), Vector2(13, 19), Vector2(21, 27),
]
## An animal digs this far from a wall's middle, m (DigSettings).
const DIGS_AT: float = 1.3
const INDOORS: Array[Vector2] = [
	Vector2(8.2, -6), Vector2(10, -6), Vector2(15.3, -7.8), Vector2(16.1, -5.75), Vector2(17.8, -7.6),
	Vector2(3.6, -14.7), Vector2(-8, -17),
]
const OUTDOORS: Array[Vector2] = [
	Vector2(7, -13), Vector2(-16, -14.3), Vector2(34, 8.6), Vector2(9.5, -13), Vector2(38, 5.5),
]

var _solids: Node3D


func before_each() -> void:
	WorldOrigin.reset()
	_solids = SOLIDS.instantiate()
	add_child_autofree(_solids)


func after_each() -> void:
	WorldOrigin.reset()


func _shapes() -> Array[CollisionShape3D]:
	var found: Array[CollisionShape3D] = []
	found.assign(_solids.find_children("*", "CollisionShape3D", true, false))
	return found


func test_every_solid_is_of_the_world_and_says_what_it_is_made_of() -> void:
	var made_of: Dictionary[StringName, StringName] = {}
	assert_gt(_shapes().size(), 0)
	for holder: CollisionShape3D in _shapes():
		var body: StaticBody3D = holder.get_parent() as StaticBody3D
		assert_not_null(body, holder.name)
		assert_eq(body.collision_layer, PhysicsLayers.WORLD, holder.name)
		var surface: SurfaceMaterial = SurfaceMaterial.of(body)
		assert_not_null(surface, "%s has a surface" % body.name)
		made_of[StringName("%s/%s" % [body.get_parent().name, body.name])] = surface.id
	assert_eq(made_of[&"Yard/Tiles"], &"tile")
	assert_eq(made_of[&"Barn/Tin"], &"tin")
	assert_eq(made_of[&"WaterHouse/Tin"], &"tin")
	assert_eq(made_of[&"House/Walls"], &"stone")
	assert_eq(made_of[&"House/Floor"], &"wood")


func test_nothing_stands_beyond_the_levelled_ground_or_hangs_over_it() -> void:
	for holder: CollisionShape3D in _shapes():
		var box: AABB = holder.shape.get_debug_mesh().get_aabb()
		var body: Node3D = holder.get_parent()
		var lowest: float = INF
		for corner: int in 8:
			var at: Vector3 = _solids.global_transform.affine_inverse() * (
				holder.global_transform * box.get_endpoint(corner)
			)
			assert_lt(Vector2(at.x, at.z).length(), LEVEL_RADIUS, "%s of %s" % [holder.name, body.name])
			lowest = minf(lowest, at.y)
		if holder.get_parent().get_child(0) == holder and body.name in ["Tiles", "Floor", "Walls", "Tin"]:
			assert_lt(lowest, 0.0, "%s goes into the ground" % body.name)


func test_nothing_of_the_chapter_is_inside_a_solid() -> void:
	await wait_physics_frames(2)
	var farm: Vector3 = PLACES.at[&"farm"]
	var space: PhysicsDirectSpaceState3D = _solids.get_world_3d().direct_space_state
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 0.12
	query.shape = ball
	query.collision_mask = PhysicsLayers.WORLD
	for id: StringName in [&"hooks", &"coat", &"yard", &"man.tag"]:
		query.transform.origin = PLACES.at[id] - farm + Vector3.UP * 1.55
		assert_eq(space.intersect_shape(query), [] as Array[Dictionary], id)
	var hooks: Vector3 = PLACES.at[&"hooks"] - farm + Vector3.UP * 1.55
	var eye: Vector3 = Vector3(13.4, 1.74, -9.2)
	var seen: Dictionary = space.intersect_ray(
		PhysicsRayQueryParameters3D.create(eye, hooks, PhysicsLayers.WORLD)
	)
	assert_eq(seen, {}, "the hooks are in sight from the kitchen")
	seen = space.intersect_ray(
		PhysicsRayQueryParameters3D.create(hooks, hooks + Vector3.RIGHT * 0.3, PhysicsLayers.WORLD)
	)
	assert_almost_eq((seen["position"] as Vector3).x, 16.0, 0.001, "and the wall is behind them")


func test_an_animal_can_go_wherever_the_chapter_needs_it() -> void:
	var land: TerrainGenerator = TerrainGenerator.new(
		GroundFixtures.SETTINGS, SITES.world_seed, SITES
	)
	var farm: Vector3 = PLACES.at[&"farm"]
	WorldOrigin.update_origin(farm)
	var baker: NavBaker = NavBaker.new()
	add_child_autofree(baker)
	baker.start_prepared(SiteNavBaking.bake(land, farm, HALF, _solids, NAV))
	for frame: int in 60:
		if baker.is_ready():
			break
		await get_tree().physics_frame
	assert_true(baker.is_ready())
	var places: Array[Vector2] = [BEDS]
	for list: Array[Vector2] in [SPOTS, MARKS, INDOORS, OUTDOORS]:
		places.append_array(list)
	places.append_array(_round(Vector2(-2, 28), Vector2(7, 4.5)))
	places.append_array(_round(Vector2(-33, -14), Vector2(2.5, 1.5)))
	var from: Vector3 = _on_map(baker, farm, SPOTS[0])
	for place: Vector2 in places:
		var at: Vector3 = _on_map(baker, farm, place)
		assert_lt(Vector2(at.x - farm.x, at.z - farm.z).distance_to(place), ON_MAP, "%s" % place)
		var way: PackedVector3Array = baker.find_path(from, at)
		assert_gt(way.size(), 0, "a way to %s" % place)
		if not way.is_empty():
			assert_lt(way[-1].distance_to(at), 0.3, "all the way to %s" % place)


## Where an animal digs at the middle of each wall of a shed.
func _round(middle: Vector2, half: Vector2) -> Array[Vector2]:
	return [
		middle + Vector2(half.x + DIGS_AT, 0), middle - Vector2(half.x + DIGS_AT, 0),
		middle + Vector2(0, half.y + DIGS_AT), middle - Vector2(0, half.y + DIGS_AT),
	]


func _on_map(baker: NavBaker, farm: Vector3, place: Vector2) -> Vector3:
	return baker.closest_point(farm + Vector3(place.x, 0.0, place.y))
