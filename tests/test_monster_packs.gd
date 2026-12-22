extends MonsterPacksCase
## MonsterPacks over the real sandbox with two dens. Offline it is the host:
## it bakes the ground, and only then spawns each den's pack on it, 2-4 m
## round the den and the same each time; a wiped pack is back once its time
## is up and nobody is near; a client never bakes, nor spawns from a bake;
## leaving the tree frees its monsters, and back in it, it bakes and spawns
## again. Picking points is checked first.


func test_points_are_drawn_on_the_ground_round_the_den_and_apart() -> void:
	var den: Vector3 = Vector3(10.0, 2.0, -5.0)
	var flat: Callable = func(wish: Vector3) -> Vector3: return wish
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var points: PackedVector3Array = SPAWN.pick(den, 3, rng, flat)
	assert_eq(points.size(), 3)
	for index: int in points.size():
		var across: float = Vector2(points[index].x - den.x, points[index].z - den.z).length()
		assert_between(across, SPAWN.min_distance, SPAWN.max_distance, "round the den")
		for other: int in index:
			assert_gte(points[index].distance_to(points[other]), SPAWN.spacing, "apart")
	rng.seed = 3
	assert_eq(SPAWN.pick(den, 3, rng, flat), points, "the same seed, the same points")
	rng.seed = 4
	assert_ne(SPAWN.pick(den, 3, rng, flat), points)
	rng.seed = 3
	var beside: PackedVector3Array = SPAWN.pick(den, 3, rng, flat, PackedVector3Array([points[0]]))
	for point: Vector3 in beside:
		assert_gte(point.distance_to(points[0]), SPAWN.spacing, "clear of what stands there")
	var no_ground: Callable = func(_wish: Vector3) -> Vector3: return NavBaker.NO_POINT
	assert_eq(SPAWN.pick(den, 3, rng, no_ground).size(), 0)
	var rock: Callable = func(wish: Vector3) -> Vector3: return wish + Vector3.UP * 3.0
	assert_eq(SPAWN.pick(den, 3, rng, rock).size(), 0, "not on a rock beside it")
	var at_the_den: Callable = func(wish: Vector3) -> Vector3: return den.lerp(wish, 0.25)
	assert_eq(SPAWN.pick(den, 3, rng, at_the_den).size(), 0, "where the ground put it")


func test_nothing_spawns_until_the_ground_is_baked_then_every_den_gets_its_pack() -> void:
	var packs: MonsterPacks = _packs()
	var early: int = 0
	for frame: int in FRAME_LIMIT:
		if packs.baker.is_ready():
			break
		early += Combat.enemies.get_monsters().size()
		await wait_physics_frames(1)
	assert_true(packs.baker.is_ready(), "baked")
	assert_eq(early, 0, "nothing before the ground")
	assert_eq(Combat.enemies.get_monsters().size(), DENS.size() * packs.pack_size())
	for den_name: String in DENS:
		var index: int = EAST if den_name == "DenEast" else NORTH
		var den: Vector3 = DENS[den_name]
		var pack: Array[Monster] = packs.get_pack(index)
		assert_eq(pack.size(), packs.archetype.pack_size, "%s's pack" % den_name)
		var starts: PackedVector3Array = _starts_of(pack)
		for slot: int in pack.size():
			assert_eq([pack[slot].den_index, pack[slot].kind], [index, &"ashmaw"])
			assert_eq(pack[slot].get_parent(), packs, "under the container")
			var start: Vector3 = starts[slot]
			var across: float = Vector2(start.x - den.x, start.z - den.z).length()
			assert_between(across, SPAWN.min_distance, SPAWN.max_distance, "%s" % den_name)
			assert_almost_eq(packs.baker.closest_point(start), start, Vector3.ONE * ON_GROUND)
			for other: int in slot:
				assert_gte(start.distance_to(starts[other]), SPAWN.spacing)


func test_a_den_draws_the_same_places_every_time() -> void:
	var first: MonsterPacks = _packs()
	assert_true(await _until_baked(first))
	var places: PackedVector3Array = _starts_of(first.get_pack(NORTH))
	first.get_node(first.nav_source).free()
	remove_child(first)
	_starts.clear()
	var second: MonsterPacks = _packs()
	assert_true(await _until_baked(second))
	assert_eq(_starts_of(second.get_pack(NORTH)), places)


func test_a_wiped_pack_comes_back_once_its_time_is_up_and_nobody_is_near() -> void:
	var packs: MonsterPacks = _packs()
	assert_true(await _until_baked(packs))
	var east: Array[Monster] = packs.get_pack(EAST)
	var places: PackedVector3Array = _starts_of(east)
	var north: Array[Monster] = packs.get_pack(NORTH)
	for monster: Monster in east:
		Combat.damage_target(monster.get_target_id(), 1000.0, &"body", NetManager.HOST_PEER_ID)
	assert_eq(packs.get_pack(EAST).size(), 0, "wiped out")
	for monster: Monster in east:
		Combat.enemies.despawn(monster)
	await wait_physics_frames(_ticks(RESPAWN_SECONDS * 0.6))
	assert_eq(packs.get_pack(EAST).size(), 0, "not before its time")
	var own: int = NetManager.local_player_id()
	var east_of_den: Vector3 = DENS["DenEast"] + Vector3.RIGHT * packs.respawn_clear_radius
	GameState.set_player_position(own, east_of_den + Vector3.LEFT)
	await wait_physics_frames(_ticks(RESPAWN_SECONDS))
	assert_eq(packs.get_pack(EAST).size(), 0, "not while someone could see it")
	GameState.set_player_position(own, east_of_den + Vector3.RIGHT)
	await wait_physics_frames(2)
	var back: Array[Monster] = packs.get_pack(EAST)
	assert_eq(back.size(), east.size(), "back once nobody is near")
	assert_eq(_starts_of(back), places, "where it started before")
	assert_eq(packs.get_pack(NORTH), north, "the other pack is left alone")


func test_leaving_the_tree_frees_every_monster_it_holds() -> void:
	var packs: MonsterPacks = _packs()
	assert_true(await _until_baked(packs))
	var monsters: Array[Monster] = Combat.enemies.get_monsters()
	assert_eq(monsters.size(), DENS.size() * packs.pack_size())
	watch_signals(EventBus)
	remove_child(packs)
	assert_eq(Combat.enemies.get_monsters().size(), 0)
	for monster: Monster in monsters:
		assert_true(monster.is_queued_for_deletion())
	assert_signal_emit_count(EventBus, "enemy_despawned", monsters.size(), "each one said")
	assert_null(Combat.enemies.spawn(&"ashmaw", 0, Vector3.ZERO, 0.0), "nowhere to spawn now")


## Points drawn while packs stand there keep clear of every monster there:
## a den's seed alone would draw its pack's own places again.
func test_spawn_points_keep_clear_of_the_monsters_there() -> void:
	var packs: MonsterPacks = _packs()
	assert_true(await _until_baked(packs))
	var den: Vector3 = DENS["DenEast"]
	var points: PackedVector3Array = packs.spawn_points(EAST, den)
	assert_gt(points.size(), 0, "there is room further round")
	for point: Vector3 in points:
		for monster: Monster in Combat.enemies.get_monsters():
			var apart: float = point.distance_to(monster.get_world_position())
			assert_gte(apart, packs.spawn.spacing, "clear of %s" % monster.name)


## Out of the tree its monsters go; put back, it bakes the ground again and
## spawns every den's pack afresh.
func test_put_back_in_the_tree_it_bakes_and_spawns_again() -> void:
	var packs: MonsterPacks = _packs()
	assert_true(await _until_baked(packs))
	var parent: Node = packs.get_parent()
	parent.remove_child(packs)
	assert_eq(Combat.enemies.get_monsters().size(), 0, "gone with it")
	await wait_physics_frames(2)
	parent.add_child(packs)
	assert_true(await _until_baked(packs), "baked again")
	await wait_physics_frames(2)
	assert_eq(Combat.enemies.get_monsters().size(), DENS.size() * packs.pack_size(), "back")
	assert_eq(packs.get_pack(NORTH).size(), packs.pack_size())


func test_a_client_never_bakes_and_bakes_its_own_once_its_session_ends() -> void:
	var branch: Node = _client_branch()
	var packs: MonsterPacks = _packs(branch)
	await wait_physics_frames(_ticks(BAKE_DELAY * 3.0))
	assert_eq(packs.baker._phase, NavBaker.Phase.IDLE, "a client leaves it to the host")
	_end_session(branch)
	assert_true(await _until_baked(packs))
	assert_eq(Combat.enemies.get_monsters().size(), DENS.size() * packs.pack_size())


func test_a_bake_that_finishes_on_a_client_spawns_nothing_till_its_session_ends() -> void:
	var branch: Node = _client_branch(false)
	var packs: MonsterPacks = _packs(branch)
	for frame: int in FRAME_LIMIT:
		if packs.baker._phase != NavBaker.Phase.IDLE:
			break
		await wait_physics_frames(1)
	assert_false(packs.baker.is_ready(), "a client before its bake is done")
	_connect_nowhere(branch)
	assert_true(await _until_baked(packs))
	await wait_physics_frames(2)
	assert_eq(Combat.enemies.get_monsters().size(), 0, "joined while it baked")
	_end_session(branch)
	await wait_physics_frames(_ticks(BAKE_DELAY * 2.0))
	assert_eq(Combat.enemies.get_monsters().size(), DENS.size() * packs.pack_size())
