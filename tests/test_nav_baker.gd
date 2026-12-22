extends GutTest
## Bakes the real sandbox's navigation on a map of its own and asks it the
## way around the Wall. One bake of the whole sandbox is shared by the tests
## that only ask it questions.

const SANDBOX_SCENE: PackedScene = preload("res://src/world/sandbox.tscn")
const SETTINGS: NavBakeSettings = preload("res://src/world/default_nav_bake.tres")
## The whole bake, from start() to ready, may take this many physics frames
## headless. Over it, the default bounds must shrink.
const BAKE_FRAME_BUDGET: int = 300
## A test stops waiting for a bake after this many physics frames.
const FRAME_LIMIT: int = 2 * BAKE_FRAME_BUDGET
## The sandbox's Wall: 16 m along x, 1 m thick, centred on x = 0, z = -24.
const WALL_LINE_Z: float = -24.0
const WALL_HALF_LENGTH: float = 8.0
const WALL_HALF_THICKNESS: float = 0.5
## 4 m in front of the Wall and 4 m behind it: 8 m apart in a straight line.
## The shortest way round the end, keeping the agent's 0.5 m clear of it, is
## 20.0 m; brushing the end with no clearance it would still be 18.5 m.
const BEFORE_WALL: Vector3 = Vector3(0.0, 0.0, -20.0)
const BEHIND_WALL: Vector3 = Vector3(0.0, 0.0, -28.0)
const SHORTEST_WAY_ROUND: float = 18.0
## No more than this: the way round must not wander off.
const LONGEST_WAY_ROUND: float = 24.0
## How far a path's ends may sit from the points asked (the baked ground
## lies a voxel or two above the collision), m.
const END_TOLERANCE: float = 0.5
## How far short of the agent's clearance a corner may cut, m.
const CLEARANCE_TOLERANCE: float = 0.1
## Each side of a practice drone, m, whose body has this radius, m.
const PAST_DRONE: Vector3 = Vector3(2.0, 0.0, 0.0)
const DRONE_RADIUS: float = 0.35
## A point above the Wall's top (which is too narrow to stand on).
const ABOVE_WALL: Vector3 = Vector3(0.0, 5.0, -24.0)
const ORIGIN_SHIFT: Vector3 = Vector3(600.0, 0.0, 0.0)
## Physics frames waited after an origin shift: a region under a moved
## parent would resync 3 to 4 ticks later.
const AFTER_SHIFT_FRAMES: int = 5
## Physics frames waited after a freed baker's bake finishes, for anything
## it might still do.
const AFTER_BAKE_FRAMES: int = 5
## A small yard built in code: three lanes along z, each crossed at z = 0 by
## a 6 m wall that collides on the WORLD layer, on another layer, or not at
## all. Only the first is level collision.
const YARD_BOUNDS: AABB = AABB(Vector3(-16.0, -2.0, -10.0), Vector3(32.0, 8.0, 20.0))
const LANE_X: PackedFloat32Array = [10.0, 0.0, -10.0]
const LANE_REACH: float = 4.0
const YARD_FLOOR_SIZE: Vector3 = Vector3(40.0, 1.0, 30.0)
const YARD_WALL_SIZE: Vector3 = Vector3(6.0, 3.0, 1.0)
## A way round a yard wall is at least this much longer than straight, m.
const DETOUR: float = 1.0

var _sandbox: Node3D
var _baker: NavBaker
var _bake_frames: int = 0
var _ready_signals: int = 0
var _path_at_ready: PackedVector3Array


func before_all() -> void:
	WorldOrigin.reset()
	_sandbox = SANDBOX_SCENE.instantiate()
	add_child(_sandbox)
	_baker = _start_baker(_sandbox, SETTINGS.default_bounds)
	_baker.ready_for_queries.connect(func() -> void: _ready_signals += 1)
	_bake_frames = await _frames_until_ready(_baker)
	gut.p("The sandbox's navigation baked in %d physics frames" % _bake_frames)


func after_each() -> void:
	if WorldOrigin.offset != Vector3i.ZERO:
		WorldOrigin.update_origin(-Vector3(WorldOrigin.offset))


func after_all() -> void:
	_baker.free()
	_sandbox.free()
	WorldOrigin.reset()


func _start_baker(source_root: Node3D, bounds: AABB) -> NavBaker:
	var baker: NavBaker = NavBaker.new()
	add_child(baker)
	baker.start(source_root, bounds)
	return baker


func _frames_until_ready(baker: NavBaker) -> int:
	var frames: int = 0
	while not baker.is_ready() and frames < FRAME_LIMIT:
		await get_tree().physics_frame
		frames += 1
	return frames


## Maps the server holds once it has freed those queued for freeing (it
## frees them at its next sync).
func _settled_map_count() -> int:
	await get_tree().physics_frame
	return NavigationServer3D.get_maps().size()


func _length(path: PackedVector3Array) -> float:
	var length: float = 0.0
	for i: int in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length


## Where the path crosses the line z = `line_z`, on x; NAN if it never does.
func _crossing_x(path: PackedVector3Array, line_z: float) -> float:
	for i: int in range(1, path.size()):
		var a: Vector3 = path[i - 1]
		var b: Vector3 = path[i]
		if (a.z - line_z) * (b.z - line_z) <= 0.0 and a.z != b.z:
			return lerpf(a.x, b.x, (line_z - a.z) / (b.z - a.z))
	return NAN


func _box(position: Vector3, size: Vector3, layer: int, collides: bool) -> CSGBox3D:
	var box: CSGBox3D = CSGBox3D.new()
	box.position = position
	box.size = size
	box.use_collision = collides
	box.collision_layer = layer
	return box


func test_bakes_the_sandbox_within_the_frame_budget() -> void:
	assert_true(_baker.is_ready(), "the sandbox's bake is ready")
	assert_lte(_bake_frames, BAKE_FRAME_BUDGET, "baked within the budget, physics frames")
	assert_eq(_ready_signals, 1, "ready_for_queries is emitted once")


func test_the_way_round_the_wall_is_far_longer_than_the_straight_line() -> void:
	var path: PackedVector3Array = _baker.find_path(BEFORE_WALL, BEHIND_WALL)
	assert_gt(path.size(), 2, "the way has corners")
	assert_lt(path[0].distance_to(BEFORE_WALL), END_TOLERANCE, "it starts where asked")
	assert_lt(path[-1].distance_to(BEHIND_WALL), END_TOLERANCE, "it ends where asked")
	var length: float = _length(path)
	var straight: float = BEFORE_WALL.distance_to(BEHIND_WALL)
	gut.p("The way round the Wall: %.2f m, for %.1f m straight" % [length, straight])
	assert_between(length, SHORTEST_WAY_ROUND, LONGEST_WAY_ROUND, "the way round, m")
	var crossing: float = absf(_crossing_x(path, WALL_LINE_Z))
	var clear_of_end: float = WALL_HALF_LENGTH + SETTINGS.agent_radius - CLEARANCE_TOLERANCE
	assert_gte(crossing, clear_of_end, "it passes the Wall's end with clearance, m")


func test_the_way_goes_round_every_practice_drone() -> void:
	for drone: StaticBody3D in _sandbox.find_children("Dummy*", "StaticBody3D", false):
		var at: Vector3 = WorldOrigin.to_world(drone.global_position)
		var path: PackedVector3Array = _baker.find_path(at + PAST_DRONE, at - PAST_DRONE)
		assert_lt(path[-1].distance_to(at - PAST_DRONE), END_TOLERANCE, "it gets past it")
		var nearest: float = INF
		for index: int in range(1, path.size()):
			var on_way: Vector3 = Geometry3D.get_closest_point_to_segment(
				at, path[index - 1], path[index]
			)
			nearest = minf(nearest, Vector2(on_way.x - at.x, on_way.z - at.z).length())
		var clear: float = DRONE_RADIUS + SETTINGS.agent_radius - SETTINGS.cell_size
		assert_gte(nearest, clear, "%s: clear of it, m" % drone.name)


func test_the_closest_point_is_on_the_ground_beside_the_wall() -> void:
	var point: Vector3 = _baker.closest_point(ABOVE_WALL)
	var beside: float = WALL_HALF_THICKNESS + SETTINGS.agent_radius
	assert_almost_eq(absf(point.z - WALL_LINE_Z), beside, CLEARANCE_TOLERANCE, "beside it, m")
	assert_almost_eq(point.y, 0.0, END_TOLERANCE, "on the ground, not on the Wall, m")


func test_queries_answer_nothing_until_the_map_is_ready() -> void:
	var maps_before: int = await _settled_map_count()
	var baker: NavBaker = _start_baker(_sandbox, SETTINGS.default_bounds)
	baker.ready_for_queries.connect(
		func() -> void: _path_at_ready = baker.find_path(BEFORE_WALL, BEHIND_WALL)
	)
	var answers: int = 0
	var polls: int = 0
	while not baker.is_ready() and polls < FRAME_LIMIT:
		if not baker.find_path(BEFORE_WALL, BEHIND_WALL).is_empty():
			answers += 1
		if baker.closest_point(ABOVE_WALL) != NavBaker.NO_POINT:
			answers += 1
		polls += 1
		await get_tree().physics_frame
	assert_gt(polls, 1, "the bake takes more than one frame")
	assert_eq(answers, 0, "no answer before ready")
	assert_eq(_path_at_ready, _baker.find_path(BEFORE_WALL, BEHIND_WALL), "the way, from ready on")
	assert_eq(NavigationServer3D.get_maps().size(), maps_before + 1, "one map of its own")
	baker.free()
	assert_eq(await _settled_map_count(), maps_before, "freed with the baker")


func test_an_origin_shift_after_the_bake_changes_no_answer() -> void:
	var path: PackedVector3Array = _baker.find_path(BEFORE_WALL, BEHIND_WALL)
	var closest: Vector3 = _baker.closest_point(ABOVE_WALL)
	WorldOrigin.update_origin(ORIGIN_SHIFT)
	await wait_physics_frames(AFTER_SHIFT_FRAMES)
	assert_ne(_sandbox.global_position, Vector3.ZERO, "the sandbox moved with the origin")
	assert_eq(_baker.find_path(BEFORE_WALL, BEHIND_WALL), path, "the same canonical way")
	assert_eq(_baker.closest_point(ABOVE_WALL), closest, "the same canonical point")


func test_a_bake_after_an_origin_shift_bakes_the_same_ground() -> void:
	WorldOrigin.update_origin(ORIGIN_SHIFT)
	var baker: NavBaker = _start_baker(_sandbox, SETTINGS.default_bounds)
	await _frames_until_ready(baker)
	assert_true(baker.is_ready(), "the shifted bake is ready")
	var expected: PackedVector3Array = _baker.find_path(BEFORE_WALL, BEHIND_WALL)
	assert_eq(baker.find_path(BEFORE_WALL, BEHIND_WALL), expected, "the same canonical way")
	baker.free()


func test_only_world_collision_blocks_the_way() -> void:
	var yard: Node3D = Node3D.new()
	add_child_autofree(yard)
	var floor_centre: Vector3 = Vector3(0.0, -0.5 * YARD_FLOOR_SIZE.y, 0.0)
	yard.add_child(_box(floor_centre, YARD_FLOOR_SIZE, PhysicsLayers.WORLD, true))
	var up: float = 0.5 * YARD_WALL_SIZE.y
	var walls: Array[CSGBox3D] = [
		_box(Vector3(LANE_X[0], up, 0.0), YARD_WALL_SIZE, PhysicsLayers.WORLD, true),
		_box(Vector3(LANE_X[1], up, 0.0), YARD_WALL_SIZE, PhysicsLayers.ENEMY_BODY, true),
		_box(Vector3(LANE_X[2], up, 0.0), YARD_WALL_SIZE, PhysicsLayers.WORLD, false),
	]
	for wall: CSGBox3D in walls:
		yard.add_child(wall)
	var baker: NavBaker = _start_baker(yard, YARD_BOUNDS)
	await _frames_until_ready(baker)
	assert_true(baker.is_ready(), "the yard's bake is ready")
	var lengths: PackedFloat32Array = []
	for x: float in LANE_X:
		var path: PackedVector3Array = baker.find_path(
			Vector3(x, 0.0, LANE_REACH), Vector3(x, 0.0, -LANE_REACH)
		)
		lengths.append(_length(path))
	var straight: float = 2.0 * LANE_REACH
	assert_gt(lengths[0], straight + DETOUR, "a WORLD wall is walked round, m")
	assert_almost_eq(lengths[1], straight, END_TOLERANCE, "another layer's wall is not, m")
	assert_almost_eq(lengths[2], straight, END_TOLERANCE, "nor one that does not collide, m")
	baker.free()


func test_freeing_mid_bake_leaves_the_bake_to_finish_alone() -> void:
	var maps_before: int = await _settled_map_count()
	var baker: NavBaker = _start_baker(_sandbox, SETTINGS.default_bounds)
	var frames: int = 0
	while baker._navigation_mesh == null and frames < FRAME_LIMIT:
		await get_tree().physics_frame
		frames += 1
	var mesh: NavigationMesh = baker._navigation_mesh
	assert_true(NavigationServer3D.is_baking_navigation_mesh(mesh), "freed while baking")
	baker.free()
	frames = 0
	while NavigationServer3D.is_baking_navigation_mesh(mesh) and frames < FRAME_LIMIT:
		await get_tree().physics_frame
		frames += 1
	await wait_physics_frames(AFTER_BAKE_FRAMES)
	assert_false(NavigationServer3D.is_baking_navigation_mesh(mesh), "the bake finished")
	assert_eq(NavigationServer3D.get_maps().size(), maps_before, "no map was made")
