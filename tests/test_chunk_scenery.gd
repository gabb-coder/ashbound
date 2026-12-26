extends StreamingCase
## What stands on the streamed ground comes with it, all at once, and goes
## with it.

## Chunks with something solid in them, canonical.
const THERE: Vector2i = Vector2i(6, -8)

var _found_at_load: Array[bool] = []


func _stream_filled() -> ChunkManager:
	manager = ChunkManager.new()
	manager.scenery_rules = load("res://src/world/scenery/default_scenery_rules.tres")
	add_child(manager)
	return manager


func _bodies(coord: Vector2i) -> Array[Node]:
	return manager._chunks[coord].get_children().filter(
		func(child: Node) -> bool: return child is StaticBody3D
	)


func test_a_chunk_is_not_there_before_its_scenery_is() -> void:
	_stream_filled()
	var note: Callable = func(coord: Vector2i) -> void:
		var boxes: int = 0
		for body: StaticBody3D in _bodies(coord):
			boxes += body.get_shape_owners().size()
		_found_at_load.append(boxes == manager.scenery.cell(coord).boxes.size())
	EventBus.chunk_loaded.connect(note)
	GameState.set_player_position(LOCAL, on_ground(THERE))
	settle()
	EventBus.chunk_loaded.disconnect(note)
	assert_eq(_found_at_load.size(), 9)
	assert_does_not_have(_found_at_load, false)
	assert_true(manager.is_ready_round(on_ground(THERE)))
	assert_eq(manager.late_builds, 1, "for whoever stood there before anything was")


func test_there_is_one_body_for_each_surface_and_no_node_for_a_box() -> void:
	_stream_filled()
	manager.require(on_ground(THERE))
	var cell: SceneryCell = manager.scenery.cell(THERE)
	var surfaces: Dictionary[SurfaceMaterial, bool] = {}
	for surface: SurfaceMaterial in cell.surfaces:
		surfaces[surface] = true
	var bodies: Array[Node] = _bodies(THERE)
	assert_gt(bodies.size(), 0)
	assert_eq(bodies.size(), surfaces.size())
	for body: StaticBody3D in bodies:
		assert_eq(body.collision_layer, PhysicsLayers.WORLD)
		assert_eq(body.collision_mask, 0)
		assert_true(surfaces.has(SurfaceMaterial.of(body)))
		assert_eq(body.get_child_count(), 0)


func test_boxes_stand_where_the_plan_has_them_wherever_the_origin_is() -> void:
	_stream_filled()
	WorldOrigin.update_origin(Vector3(448.0, 0.0, -512.0))
	manager.require(on_ground(THERE))
	for shift: Vector3 in [Vector3.ZERO, Vector3(900.0, 0.0, -300.0)]:
		WorldOrigin.update_origin(shift)
		var stood: Array[Vector3] = []
		for body: StaticBody3D in _bodies(THERE):
			for holder: int in body.get_shape_owners():
				var at: Transform3D = body.global_transform * body.shape_owner_get_transform(holder)
				stood.append(WorldOrigin.to_world(at.origin))
		for box: Transform3D in manager.scenery.cell(THERE).boxes:
			assert_true(stood.any(func(at: Vector3) -> bool:
				return at.distance_to(box.origin) < 0.01), "%v" % box.origin)


func test_all_of_it_goes_with_the_ground() -> void:
	_stream_filled()
	manager.require(on_ground(THERE))
	var body: StaticBody3D = _bodies(THERE)[0]
	GameState.set_player_position(LOCAL, on_ground(THERE + Vector2i(9, 0)))
	settle()
	assert_false(manager.has_chunk(THERE))
	assert_false(body.is_inside_tree())


func test_a_walk_over_filled_land_never_waits_for_it() -> void:
	_stream_filled()
	var from: Vector3 = on_ground(THERE)
	GameState.set_player_position(LOCAL, from)
	settle()
	manager.late_builds = 0
	# At a sprint, 7 m/s, for a minute.
	for tick: int in 60 * 60:
		GameState.set_player_position(LOCAL, from + Vector3(tick * 7.0 / 60.0, 0.0, 0.0))
		manager._physics_process(1.0 / 60.0)
		manager._process(1.0 / 60.0)
	assert_eq(manager.late_builds, 0)


## Boxes the bodies made so far for `job` have.
func _boxes_made(job: ChunkJob) -> int:
	var count: int = 0
	if job._bodies != null:
		for body: StaticBody3D in job._bodies._by_surface.values():
			count += body.get_shape_owners().size()
	return count


func test_no_step_makes_more_than_its_portion_of_the_bodies() -> void:
	_stream_filled()
	var cell: SceneryCell = manager.scenery.cell(THERE)
	var job: ChunkJob = ChunkJob.new(manager.generator, manager.scenery, THERE)
	var before: int = 0
	var portions: int = 0
	while not job.is_done():
		job.step(TerrainChunk.SIDE)
		var made: int = _boxes_made(job)
		assert_between(made - before, 0, ChunkJob.BOXES_PER_STEP)
		portions += 1 if made > before else 0
		before = made
	assert_gt(cell.boxes.size(), ChunkJob.BOXES_PER_STEP, "or there is nothing to see here")
	assert_eq(portions, ceili(float(cell.boxes.size()) / ChunkJob.BOXES_PER_STEP))
	assert_eq(before, cell.boxes.size())


func test_bodies_nobody_comes_for_are_let_go() -> void:
	_stream_filled()
	var job: ChunkJob = ChunkJob.new(manager.generator, manager.scenery, THERE)
	while _boxes_made(job) == 0:
		job.step(TerrainChunk.SIDE)
	var body: StaticBody3D = job._bodies._by_surface.values()[0]
	assert_true(is_instance_valid(body))
	job = null
	assert_false(is_instance_valid(body))


func test_ground_that_is_wanted_at_once_is_whole_however_far_it_was() -> void:
	_stream_filled()
	var boxes: int = manager.scenery.cell(THERE).boxes.size()
	GameState.set_player_position(LOCAL, on_ground(THERE + Vector2i(1, 0)))
	manager._follow_users()
	# Begun, with some of its bodies made, when somebody is put down there.
	while manager._job == null or manager._job.coord != THERE or _boxes_made(manager._job) == 0:
		assert_true(manager._step_missing())
	manager.require(on_ground(THERE))
	assert_true(manager.has_chunk(THERE))
	var stood: int = 0
	for body: StaticBody3D in _bodies(THERE):
		stood += body.get_shape_owners().size()
	assert_eq(stood, boxes)
