extends MonsterPacksCase
## MonsterPacks while the story is played: fetchers live there, the ground is
## baked, and nothing spawns or comes back by itself; free roam is as it was,
## before and after.

const FREE: GameState.WorldKind = GameState.WorldKind.FREE
const STORY: GameState.WorldKind = GameState.WorldKind.STORY


func after_each() -> void:
	GameState.world_kind = FREE
	super.after_each()


func test_in_the_story_it_bakes_but_nothing_comes_by_itself() -> void:
	GameState.world_kind = STORY
	var packs: MonsterPacks = _packs()
	assert_false(packs.automatic)
	assert_eq(packs.archetype, MonsterPacks.FETCHER)
	assert_true(await _until_baked(packs), "there is ground to come over")
	await wait_physics_frames(_ticks(RESPAWN_SECONDS * 2.0))
	assert_eq(Combat.enemies.get_monsters().size(), 0)
	assert_eq(packs.minds.coordinator_for(NORTH).archetype, MonsterPacks.FETCHER)


func test_a_pack_from_before_the_story_is_not_brought_back_in_it() -> void:
	var packs: MonsterPacks = _packs()
	assert_true(await _until_baked(packs))
	assert_gt(packs.get_pack(NORTH).size(), 0)
	GameState.world_kind = STORY
	for monster: Monster in Combat.enemies.get_monsters():
		Combat.enemies.despawn(monster)
	await wait_physics_frames(_ticks(RESPAWN_SECONDS * 2.0))
	assert_eq(Combat.enemies.get_monsters().size(), 0)


func test_the_story_told_in_the_yard_reaches_its_ears_and_its_packs() -> void:
	var packs: MonsterPacks = _packs()
	packs.automatic = false
	assert_ne(packs.minds.coordinator_for(NORTH).archetype, MonsterPacks.FETCHER)
	GameState.world_kind = STORY
	assert_eq(packs.minds.hearing.settings, MonsterPacks.FETCHER.perception)
	assert_eq(packs.minds.coordinator_for(NORTH).archetype, MonsterPacks.FETCHER)


func test_free_roam_is_as_it_was() -> void:
	var packs: MonsterPacks = _packs()
	assert_true(packs.automatic)
	assert_eq(packs.archetype.id, &"ashmaw")


func test_a_guest_learns_of_the_story_and_goes_back_to_its_own() -> void:
	var packs: MonsterPacks = _packs()
	assert_true(await _until_baked(packs))
	var before: MonsterArchetype = packs.archetype
	for monster: Monster in Combat.enemies.get_monsters():
		Combat.enemies.despawn(monster)
	packs._packs.clear()
	GameState.world_kind = STORY
	assert_eq([packs.archetype, packs.automatic], [MonsterPacks.FETCHER, false])
	await wait_physics_frames(_ticks(RESPAWN_SECONDS * 2.0))
	assert_eq(Combat.enemies.get_monsters().size(), 0, "none of its own")
	GameState.world_kind = FREE
	assert_eq([packs.archetype, packs.automatic], [before, true])
	assert_eq(
		Combat.enemies.get_monsters().size(), DENS.size() * packs.pack_size(), "its packs again"
	)
