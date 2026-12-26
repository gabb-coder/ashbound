extends GutTest
## Still bodies in a level's walking map: walls put up in code are walked
## round, what the story puts down is not in it, a loose box top is no ground,
## and with the ground itself not ready yet nothing is baked at all.

const BOUNDS: AABB = AABB(Vector3(-10.0, -2.0, -10.0), Vector3(20.0, 8.0, 20.0))
const FLOOR: Vector3 = Vector3(16.0, 1.0, 16.0)
## A wall across the middle with a way round one end, and its two sides.
const WALL: Vector3 = Vector3(12.0, 2.8, 0.6)
const WALL_AT: Vector3 = Vector3(-2.0, 1.4, 0.0)
const BEFORE: Vector3 = Vector3(-6.0, 0.0, 3.0)
const BEHIND: Vector3 = Vector3(-6.0, 0.0, -3.0)
const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
const FRAME_LIMIT: int = 300
const CORNERS_OF_A_BOX: int = 36


func before_each() -> void:
	WorldOrigin.reset()


func _level() -> Node3D:
	var level: Node3D = Node3D.new()
	var ground: CSGBox3D = CSGBox3D.new()
	ground.size = FLOOR
	ground.position = Vector3.DOWN * FLOOR.y * 0.5
	ground.use_collision = true
	ground.collision_layer = PhysicsLayers.WORLD
	level.add_child(ground)
	add_child_autofree(level)
	return level


func _wall() -> StaticBody3D:
	var solid: ScenerySolid = ScenerySolid.make(
		Transform3D(Basis.IDENTITY, WALL_AT), WALL * 0.5, STONE
	)
	return SceneryBodies.make([solid])[0]


## The way from one side to the other, m, once `level` has been baked.
func _way_past(level: Node3D) -> float:
	var baker: NavBaker = NavBaker.new()
	add_child_autofree(baker)
	baker.start(level, BOUNDS)
	for frame: int in FRAME_LIMIT:
		if baker.is_ready():
			break
		await wait_physics_frames(1)
	assert_true(baker.is_ready())
	var top: Vector3 = Vector3(WALL_AT.x, WALL.y, WALL_AT.z)
	assert_lt(baker.closest_point(top).y, 0.5, "nobody walks on the wall")
	var way: PackedVector3Array = baker.find_path(BEFORE, BEHIND)
	var length: float = 0.0
	for index: int in range(1, way.size()):
		length += way[index].distance_to(way[index - 1])
	return length


func test_a_wall_put_up_in_code_is_walked_round() -> void:
	var level: Node3D = _level()
	level.add_child(_wall())
	assert_gt(await _way_past(level), 18.0, "round its end")


func test_what_the_story_puts_down_is_not_in_it() -> void:
	var level: Node3D = _level()
	var loader: StoryLevelLoader = StoryLevelLoader.new()
	loader.add_child(_wall())
	level.add_child(loader)
	assert_almost_eq(await _way_past(level), BEFORE.distance_to(BEHIND), 0.3, "straight through")


func test_nothing_is_gathered_until_the_ground_is_there() -> void:
	var level: Node3D = _level()
	level.add_child(_wall())
	var source: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	var first: int = NavSource.add_level(source, level)
	assert_true(first == 0 or first >= CORNERS_OF_A_BOX * 2, "all of it or nothing")
	await wait_physics_frames(3)
	source = NavigationMeshSourceGeometryData3D.new()
	assert_eq(NavSource.add_level(source, level), CORNERS_OF_A_BOX * 2, "ground and wall")


func test_bodies_of_other_layers_and_shapes_switched_off_are_left_out() -> void:
	var level: Node3D = _level()
	var other: StaticBody3D = _wall()
	other.collision_layer = PhysicsLayers.INTERACTABLE
	level.add_child(other)
	var off: StaticBody3D = _wall()
	for holder: int in off.get_shape_owners():
		off.shape_owner_set_disabled(holder, true)
	level.add_child(off)
	await wait_physics_frames(3)
	var source: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	assert_eq(NavSource.add_level(source, level), CORNERS_OF_A_BOX, "the ground alone")
