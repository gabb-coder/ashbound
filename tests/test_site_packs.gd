extends FarmCase
## Monsters at a place of their own beside the arena's (MonsterPacks.site_nav,
## EnemySync): each place keeps its kind, its ground and its packs, and takes
## away only its own.


func test_a_place_keeps_its_own_kind_ground_and_pack_beside_the_arenas() -> void:
	assert_eq(Combat.enemies.get_container(), arena, "others go where they always did")
	var there: Monster = blind(Vector2(-6, -6))
	var here: Monster = Combat.enemies.spawn(MonsterKinds.ASHMAW, -1, Vector3(0, 0, 5), 0.0)
	assert_eq([there.get_parent(), here.get_parent()], [farm, arena])
	assert_eq([there.kind, here.kind], [MonsterKinds.FETCHER_BLIND, MonsterKinds.ASHMAW])
	assert_eq(farm.minds.members(), [there] as Array[Monster])
	assert_eq(arena.minds.members(), [here] as Array[Monster])
	await pass_time(0.5)
	assert_lt(MonsterBrain.of(there).home.distance_to(TestFarm.ground_at(DENS[0])), 0.1)
	assert_not_null(MonsterBrain.of(there).steering, "it thinks, on the farm's ground")


func test_a_place_going_takes_its_own_monsters_and_no_others() -> void:
	var there: Monster = blind(Vector2(-6, -6))
	var id: int = there.get_target_id()
	var here: Monster = Combat.enemies.spawn(MonsterKinds.ASHMAW, -1, Vector3(0, 0, 5), 0.0)
	watch_signals(EventBus)
	farm.free()
	await get_tree().process_frame
	assert_null(Combat.enemies.get_monster(id))
	assert_signal_emitted_with_parameters(EventBus, "enemy_despawned", [id])
	assert_true(is_instance_valid(here))
	assert_eq(Combat.enemies.get_container(), arena, "and the arena's is still the one")


func test_the_story_leaves_a_place_what_it_is() -> void:
	GameState.world_kind = GameState.WorldKind.STORY
	assert_eq(arena.archetype, MonsterPacks.FETCHER)
	assert_eq(farm.archetype, kind)
	GameState.world_kind = GameState.WorldKind.FREE
	assert_eq(farm.archetype, kind)
	assert_false(farm.automatic)


func test_a_map_of_another_land_is_not_walked_on() -> void:
	var other: MonsterPacks = MonsterPacks.new()
	other.site_nav = MAP.duplicate()
	other.site_nav.ground_seed = SEED + 1
	other.automatic = false
	other.bake_delay_seconds = 0.0
	add_child_autofree(other)
	await pass_time(0.3)
	assert_false(other.baker.is_ready())
	other.site_nav.ground_seed = SEED
	other.site_nav.land_hash = SiteLayout.hash_of(SiteLayout.new())
	other._start_bake()
	await pass_time(0.3)
	assert_false(other.baker.is_ready(), "the same hills with other levelled places")
	other.site_nav.land_hash = MAP.land_hash
	other._start_bake()
	assert_true(await until(func() -> bool: return other.baker.is_ready(), 1.0))


func test_it_walks_the_farm_with_the_origin_anywhere() -> void:
	set_fast(true)
	var monster: Monster = blind(Vector2(-6, -6))
	monster.set_state(Id.INVESTIGATE, TestFarm.ground_at(Vector2(6, 14)), Percept.Kind.THREAT)
	await pass_time(1.5)
	move_origin(TestFarm.ground_at(Vector2(520, 0)))
	var came: bool = await until(func() -> bool:
		return offset_of(monster).distance_to(Vector2(6, 14)) < 2.0, 12.0)
	assert_true(came, "through the gate and there, from %s" % offset_of(monster))
	var at: Vector3 = monster.get_world_position()
	assert_almost_eq(at.y, manager.ground_height(at), 0.05, "with its feet on the ground")
