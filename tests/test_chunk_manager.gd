extends StreamingCase
## Ground made round the players, on the host and on a client: always there
## before they are, gone once nobody is near, and made anew when the world
## becomes another.

const QUIET_PORT: int = 47797
const DELTA: float = 1.0 / 60.0
## How long a monster nobody is near is watched, s: a fall of 120 m.
const MINDED_SECONDS: float = 5.0


func _local_at(coord: Vector2i, offset: Vector2 = Vector2.ZERO) -> void:
	GameState.set_player_position(LOCAL, on_ground(coord, offset))


func _block_is_there(coord: Vector2i) -> bool:
	return ChunkRing.wanted([on_ground(coord)], 1, manager.terrain).all(manager.has_chunk)


## Height at which an engine ray straight down meets loaded ground, m.
func _solid_height(world_position: Vector3) -> float:
	var local: Vector3 = WorldOrigin.to_local(world_position)
	var hit: Dictionary = get_tree().root.find_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(
			local + Vector3.UP * 5.0, local + Vector3.DOWN * 5.0, PhysicsLayers.WORLD
		)
	)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF


func test_ground_is_made_round_the_player_and_announced() -> void:
	_local_at(FAR)
	stream()
	settle()
	assert_true(_block_is_there(FAR))
	assert_true(manager.is_ready_round(on_ground(FAR)))
	assert_eq(manager.chunk_count(), 9)
	assert_eq(loaded.size(), 9, "each announced once")
	assert_eq(unloaded.size(), 0)


func test_the_players_own_chunk_comes_first() -> void:
	_local_at(FAR)
	stream()
	assert_eq(loaded, [FAR] as Array[Vector2i], "at once, with the world")
	settle()
	assert_eq(manager.late_builds, 0)


func test_what_is_loaded_is_the_ground_everyone_works_out() -> void:
	_local_at(FAR)
	stream()
	settle()
	await wait_physics_frames(1)
	for offset: Vector2 in [Vector2.ZERO, Vector2(31.5, -31.5), Vector2(-40.25, 60.75)]:
		var at: Vector3 = on_ground(FAR, offset)
		assert_almost_eq(_solid_height(at), at.y, 0.01)
		assert_almost_eq(manager.ground_height(at), at.y, 0.0001)


func test_the_pad_is_left_to_the_level() -> void:
	GameState.set_player_position(LOCAL, Vector3.ZERO)
	stream()
	settle()
	assert_eq(manager.chunk_count(), 0)
	assert_eq(manager.late_builds, 0, "and is not missed")


func test_the_time_spent_in_a_frame_is_bounded() -> void:
	_local_at(FAR)
	stream()
	manager.streaming = GroundStreaming.new()
	manager.streaming.budget = 0.0
	var before: int = loaded.size()
	manager._physics_process(DELTA)
	manager._process(DELTA)
	assert_eq(loaded.size(), before, "one step does not make a chunk")
	var slow: int = settle()
	assert_gt(slow, 8 * TerrainChunk.SIDE / manager.streaming.rows_per_step, "a step a frame")


func test_covered_ground_is_made_much_faster() -> void:
	var streaming: GroundStreaming = load("res://src/world/default_ground_streaming.tres")
	assert_eq(streaming.budget_usec(false, DELTA), 2000)
	assert_eq(streaming.budget_usec(true, DELTA), 12000)
	assert_eq(streaming.budget_usec(true, 0.1), 50000, "half of a slow frame")
	assert_eq(streaming.budget_usec(true, 5.0), 150000, "but not of any stall")
	assert_eq(streaming.budget_usec(false, 0.1), 2000, "seen, a slow frame gets no slower")
	_local_at(FAR)
	stream()
	manager.is_covered = true
	var before: int = Time.get_ticks_usec()
	manager._process(DELTA)
	assert_between(manager.frame_deadline - before, 12000, 13000)
	# The engine says that no frame took longer than a few ticks; the clock knows.
	OS.delay_msec(200)
	before = Time.get_ticks_usec()
	manager._process(DELTA)
	assert_between(manager.frame_deadline - before, 95000, 125000)


func test_travelling_at_thirty_metres_a_second_never_outruns_the_ground() -> void:
	_local_at(FAR)
	stream()
	settle()
	var direction: Vector3 = Vector3(0.8, 0.0, 0.6)
	var at: Vector3 = on_ground(FAR)
	for _tick: int in 60 * 60:
		at += direction * 30.0 * DELTA
		GameState.set_player_position(LOCAL, at)
		manager._physics_process(DELTA)
		manager._process(DELTA)
		if not manager.has_chunk(TerrainSettings.chunk_at(at.x, at.z)):
			fail_test("no ground at %s" % at)
			break
	assert_eq(manager.late_builds, 0)
	assert_lt(manager.chunk_count(), 26, "and what is behind goes")
	assert_eq(loaded.size() - unloaded.size(), manager.chunk_count())


func test_walking_to_and_fro_over_a_border_makes_nothing_twice() -> void:
	_local_at(FAR)
	stream()
	settle()
	for _turn: int in 5:
		_local_at(FAR + Vector2i.RIGHT)
		settle()
		_local_at(FAR)
		settle()
	assert_eq(loaded.size(), 12)
	assert_eq(unloaded.size(), 0)


func test_a_player_that_turns_up_without_ground_gets_it_the_same_tick() -> void:
	_local_at(FAR)
	stream()
	settle()
	_local_at(Vector2i(50, -40))
	manager._physics_process(DELTA)
	assert_true(manager.has_chunk(Vector2i(50, -40)))
	assert_eq(manager.late_builds, 1, "and it is counted")


func test_ground_asked_for_is_there_at_once_all_round_the_body() -> void:
	stream()
	var corner: Vector3 = Vector3(20.0 * CHUNK + 0.3, 0.0, 20.0 * CHUNK - 0.3)
	manager.require(corner)
	assert_eq(manager.chunk_count(), 4, "a body at a corner touches four")
	manager.require(corner)
	assert_eq(loaded.size(), 4, "asking again makes nothing")
	manager.require(Vector3(20.5 * CHUNK, 0.0, 25.5 * CHUNK))
	assert_eq(loaded.size(), 5)


func test_ground_asked_for_while_it_is_being_made_is_made_once() -> void:
	_local_at(FAR)
	stream()
	manager.streaming = GroundStreaming.new()
	manager.streaming.budget = 0.0
	manager._physics_process(DELTA)
	manager._process(DELTA)
	var making: Vector2i = manager._job.coord
	assert_not_null(manager._job)
	manager.require(on_ground(making))
	assert_true(manager.has_chunk(making))
	settle()
	assert_eq(loaded.count(making), 1)
	assert_eq(manager.chunk_count(), 9)


func test_ground_that_can_wait_is_made_in_its_turn_a_little_each_frame() -> void:
	_local_at(FAR)
	stream()
	settle()
	manager.streaming = GroundStreaming.new()
	manager.streaming.budget = 0.0
	var there: Vector3 = Vector3(20.0 * CHUNK + 0.3, 0.0, 20.0 * CHUNK - 0.3)
	assert_false(manager.ask_for(there))
	assert_false(manager.ask_for(there), "nothing is made on the spot")
	assert_eq(loaded.size(), 9)
	manager._process(DELTA)
	assert_false(manager.ask_for(there), "nor all in a frame")
	manager.streaming.budget = 1.0
	settle()
	assert_true(manager.ask_for(there))
	assert_eq(loaded.size(), 13, "what a body touches, each once")


func test_the_host_keeps_ground_round_everyone() -> void:
	var places: Array[Vector2i] = [FAR, Vector2i(-30, 8), Vector2i(60, -50), Vector2i(3, 90)]
	_local_at(places[0])
	stream()
	GameState.add_player(LOCAL)
	for index: int in range(1, 4):
		add_teammate(LOCAL + index, on_ground(places[index]))
	settle()
	assert_eq(manager.chunk_count(), 4 * 9)
	for place: Vector2i in places:
		assert_true(_block_is_there(place), str(place))
	assert_eq(manager.late_builds, 0)


func test_ground_only_a_leaving_player_needed_goes() -> void:
	_local_at(FAR)
	stream()
	add_teammate(LOCAL + 1, on_ground(Vector2i(-30, 8)))
	settle()
	assert_eq(manager.chunk_count(), 18)
	GameState.remove_player(LOCAL + 1)
	GameState.clear_player_position(LOCAL + 1)
	settle()
	assert_eq(manager.chunk_count(), 9)
	assert_eq(unloaded.size(), 9)
	assert_true(_block_is_there(FAR))


func test_the_host_keeps_ground_under_a_monster_when_the_last_player_leaves_it() -> void:
	var beside_pad: Vector3 = Vector3(129.0, 0.0, 34.0)
	GameState.set_player_position(LOCAL, Vector3(-60.0, 0.0, 60.0))
	stream()
	add_teammate(LOCAL + 1, beside_pad)
	settle()
	await wait_physics_frames(1)
	var packs: MonsterPacks = MonsterPacks.new()
	add_child(packs)
	var at: Vector3 = beside_pad + Vector3.UP * manager.ground_height(beside_pad)
	var monster: Monster = Combat.enemies.spawn(&"ashmaw", -1, at, 0.0)
	await wait_physics_frames(30)
	GameState.remove_player(LOCAL + 1)
	GameState.clear_player_position(LOCAL + 1)
	await wait_seconds(MINDED_SECONDS)
	at = monster.get_world_position()
	var chunk: Vector2i = TerrainSettings.chunk_at(at.x, at.z)
	gut.p("it stands at %s, chunk %s" % [at, chunk])
	assert_false(manager.terrain.is_pad(chunk), "off the pad, or this shows nothing")
	assert_almost_eq(at.y, manager.ground_height(at), 0.2)
	packs.free()
	settle()
	assert_eq(manager.chunk_count(), 0, "and with it the ground goes")


func test_solo_monsters_keep_their_ground_while_a_join_is_tried() -> void:
	var beside_pad: Vector3 = Vector3(129.0, 0.0, 34.0)
	GameState.set_player_position(LOCAL, on_ground(FAR))
	stream()
	manager.require(beside_pad)
	var packs: MonsterPacks = MonsterPacks.new()
	add_child(packs)
	var at: Vector3 = beside_pad + Vector3.UP * manager.ground_height(beside_pad)
	var monster: Monster = Combat.enemies.spawn(&"ashmaw", -1, at, 0.0)
	settle()
	assert_eq(NetManager.join_game("127.0.0.1", QUIET_PORT), OK)
	await wait_physics_frames(10)
	at = monster.get_world_position()
	var chunk: Vector2i = TerrainSettings.chunk_at(at.x, at.z)
	assert_false(manager.terrain.is_pad(chunk), "off the pad, or this shows nothing")
	assert_true(manager.has_chunk(chunk))
	packs.free()


func test_a_client_keeps_ground_only_round_itself() -> void:
	assert_eq(NetManager.join_game("127.0.0.1", QUIET_PORT), OK)
	assert_false(NetManager.is_host())
	_local_at(FAR)
	stream()
	add_teammate(LOCAL + 1, on_ground(Vector2i(-30, 8)))
	settle()
	assert_eq(manager.chunk_count(), 9)
	assert_true(_block_is_there(FAR))


func test_a_reported_place_outside_the_world_makes_no_ground() -> void:
	_local_at(FAR)
	stream()
	var id: int = LOCAL + 1
	for at: Vector3 in [
		Vector3(NAN, 0.0, 0.0), Vector3(0.0, 0.0, INF), Vector3(1.0e30, 0.0, 0.0),
		Vector3(9000.0, 0.0, 0.0),
	]:
		add_teammate(id, at)
		id += 1
		settle()
		GameState.remove_player(id - 1)
	assert_eq(manager.chunk_count(), 9)
	manager.require(Vector3(NAN, 0.0, 0.0))
	manager.require(Vector3(1.0e30, 0.0, 0.0))
	assert_eq(manager.chunk_count(), 9)


func test_a_moment_without_a_player_keeps_the_ground() -> void:
	_local_at(FAR)
	stream()
	settle()
	GameState.clear_player_position(LOCAL)
	settle()
	assert_eq(manager.chunk_count(), 9)


func test_another_seed_makes_other_ground_under_the_player_at_once() -> void:
	_local_at(FAR)
	stream()
	settle()
	GameState.ground_seed = SEED + 1
	assert_eq(unloaded.size(), 9, "all the old ground went")
	assert_true(manager.has_chunk(FAR))
	assert_eq(manager.chunk_count(), 1)
	await wait_physics_frames(1)
	var at: Vector3 = on_ground(FAR)
	var expected: float = GroundFixtures.ground(SEED + 1).ground_height(at.x, at.z)
	assert_almost_eq(manager.ground_height(at), expected, 0.0001)
	assert_almost_eq(_solid_height(Vector3(at.x, expected, at.z)), expected, 0.01)
	settle()
	assert_eq(manager.chunk_count(), 9)
	assert_eq(manager.late_builds, 0)


func test_the_ground_moves_with_the_floating_origin() -> void:
	_local_at(FAR)
	stream()
	settle()
	var at: Vector3 = on_ground(FAR, Vector2(5.0, 9.0))
	await wait_physics_frames(1)
	assert_almost_eq(_solid_height(at), at.y, 0.01)
	WorldOrigin.update_origin(at)
	assert_ne(WorldOrigin.offset, Vector3i.ZERO)
	assert_almost_eq(_solid_height(at), at.y - WorldOrigin.offset.y, 0.01, "the same tick")
	_local_at(FAR + Vector2i(3, 0))
	settle()
	await wait_physics_frames(1)
	var next: Vector3 = on_ground(FAR + Vector2i(3, 0))
	assert_almost_eq(_solid_height(next), next.y - WorldOrigin.offset.y, 0.01, "new ground too")


func test_ground_started_after_the_origin_moved_lies_right() -> void:
	var at: Vector3 = on_ground(FAR)
	WorldOrigin.update_origin(at)
	_local_at(FAR)
	stream()
	settle()
	await wait_physics_frames(1)
	assert_almost_eq(_solid_height(at), at.y - WorldOrigin.offset.y, 0.01)


func test_rays_meet_ground_nobody_has_loaded_only_while_it_is_streamed() -> void:
	stream()
	assert_eq(ChunkManager.active, manager)
	var at: Vector3 = on_ground(Vector2i(20, 20))
	var space: PhysicsDirectSpaceState3D = get_tree().root.find_world_3d().direct_space_state
	var hit: Dictionary = WorldRay.cast(space, at + Vector3.UP * 3.0, at + Vector3.DOWN * 3.0)
	assert_false(hit.is_empty())
	assert_eq(hit.get("collider"), manager)
	assert_almost_eq((hit["position"] as Vector3).y, at.y, 0.01)
	manager.free()
	assert_null(ChunkManager.active)
	assert_null(WorldRay.far_ground)


func test_long_rays_over_loaded_and_missing_ground_agree_with_the_engines_triangles() -> void:
	_local_at(FAR)
	stream()
	settle()
	assert_lt(manager.chunk_count(), 25, "the outer ring of the block is not loaded")
	var corner: Vector2i = (FAR - Vector2i(2, 2)) * CHUNK
	var size: int = CHUNK * 5
	var mesh: StaticBody3D = GroundFixtures.mesh(manager.generator, corner, size)
	mesh.collision_layer = PhysicsLayers.INTERACTABLE
	add_child_autofree(mesh)
	await wait_physics_frames(2)
	var space: PhysicsDirectSpaceState3D = get_tree().root.find_world_3d().direct_space_state
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var met: int = 0
	var wrong: int = 0
	for _ray: int in 1500:
		var ends: PackedVector3Array = []
		for _end: int in 2:
			var x: float = corner.x + rng.randf_range(1.0, size - 1.0)
			var z: float = corner.y + rng.randf_range(1.0, size - 1.0)
			ends.append(Vector3(x, manager.generator.ground_height(x, z) + rng.randf() * 3.0, z))
		ends[1].y -= 1.0
		var expected: Dictionary = space.intersect_ray(
			PhysicsRayQueryParameters3D.create(ends[0], ends[1], PhysicsLayers.INTERACTABLE)
		)
		var found: Dictionary = WorldRay.cast(space, ends[0], ends[1])
		if expected.is_empty() != found.is_empty():
			wrong += 1
		elif not expected.is_empty():
			met += 1
			var apart: float = (expected["position"] as Vector3).distance_to(found["position"])
			wrong += 1 if apart > 0.02 else 0
	gut.p("%d of 1500 rays met the ground" % met)
	assert_gt(met, 700)
	assert_eq(wrong, 0)
