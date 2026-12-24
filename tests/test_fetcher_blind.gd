extends FarmCase
## The blind fetcher (archetypes/fetcher_blind.tres) with its real brain, on
## the farm's ground: a silent player is nothing to it past 4.5 m from its
## head, whatever they do, and is felt within that all round, in front of it
## or behind; it hears far and well, goes to what it heard, casts about and
## loses interest; and it hunts and bites who it has felt.

const ROUND: Array[Vector2] = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
## Open ground south of the yard.
const OPEN: Vector2 = Vector2(4, 24)

var _roam_radius: float


func before_each() -> void:
	await super()
	# It stays where it is put until something draws it.
	_roam_radius = kind.roam_radius
	kind.roam_radius = 0.6
	(farm.get_dens()[0] as Node3D).global_position = WorldOrigin.to_local(TestFarm.ground_at(OPEN))


func after_each() -> void:
	kind.roam_radius = _roam_radius
	super()


func test_a_silent_player_six_metres_off_is_never_noticed() -> void:
	var monster: Monster = blind(OPEN)
	var player: Player = person(OPEN + ROUND[0] * 6.0)
	for way: Vector2 in ROUND:
		put(player, OPEN + way * 6.0)
		await pass_time(3.0)
	# Nor one running by, if they could do it without a sound.
	for step: int in 120:
		put(player, OPEN + Vector2(-6.0, -6.0) + Vector2(step * 0.1, 0.0))
		player.velocity = Vector3(6.0, 0.0, 0.0)
		await get_tree().physics_frame
	assert_eq(states_of(monster).filter(func(id: int) -> bool: return id != Id.ROAM), [])
	assert_true(MonsterBrain.of(monster).perception.spotted_peers().is_empty())


func test_a_silent_player_three_metres_off_is_felt_all_round() -> void:
	for way: Vector2 in ROUND:
		var monster: Monster = blind(OPEN)
		await pass_time(0.5)
		var player: Player = person(OPEN + way * 3.0)
		var felt: bool = await until(func() -> bool: return monster.state != Id.ROAM, 3.0)
		assert_true(felt, "at %s" % way)
		assert_true(states_of(monster).any(
			func(id: int) -> bool: return id == Id.HOWL or id == Id.HUNT
		) or await until(func() -> bool: return Id.HOWL in states_of(monster), 2.0))
		player.free()
		Combat.enemies.despawn(monster)
		farm.minds.coordinator_for(0)._last_howl = -INF
		await get_tree().process_frame


func test_it_goes_to_a_noise_forty_metres_off_searches_and_loses_interest() -> void:
	set_fast(true)
	var monster: Monster = blind(OPEN)
	await pass_time(0.5)
	var there: Vector2 = OPEN + Vector2(28, 28)
	sound(&"footstep_tile", 40.0, there)
	assert_true(await until(func() -> bool: return monster.state == Id.INVESTIGATE, 1.0), "heard")
	var went: bool = await until(func() -> bool: return monster.state == Id.SEARCH, 20.0)
	assert_true(went, "it gets there")
	assert_lt(offset_of(monster).distance_to(there), 5.0, "to where the noise was")
	assert_true(await until(func() -> bool: return monster.state == Id.ROAM, 60.0), "then it stops")
	assert_true(await until(
		func() -> bool: return offset_of(monster).distance_to(OPEN) < 3.0, 150.0
	), "and goes home")


func test_footfalls_draw_it_from_as_far_as_the_table_says() -> void:
	var steps: SoundSet = preload("res://src/audio/sets/footstep_stone.tres")
	var foley: FoleySettings = FoleySettings.new()
	var rules: PerceptionSettings = kind.perception
	var walking: float = NoiseRules.reach(steps, foley.walk_loudness, rules)
	var sprinting: float = NoiseRules.reach(steps, foley.sprint_loudness, rules)
	gut.p("On stone it hears a walk %.1f m off, a sprint %.1f m" % [walking, sprinting])
	assert_almost_eq(walking, 14.4, 0.1)
	assert_almost_eq(sprinting, 28.8, 0.1)
	var monster: Monster = blind(OPEN)
	await pass_time(0.5)
	Sounds.make(steps, TestFarm.ground_at(OPEN + Vector2(0, 18)), foley.walk_loudness)
	await pass_time(0.5)
	assert_eq(monster.state, Id.ROAM, "a walk 18 m off is too far")
	Sounds.make(steps, TestFarm.ground_at(OPEN + Vector2(0, 18)), foley.sprint_loudness)
	assert_true(await until(func() -> bool: return monster.state == Id.INVESTIGATE, 0.5))


func test_it_circles_close_and_bites() -> void:
	var monster: Monster = blind(OPEN)
	var player: Player = person(OPEN + Vector2(0, -3.0))
	var full: float = Combat.player_health.get_health(HOST)
	var bitten: bool = await until(
		func() -> bool: return Combat.player_health.get_health(HOST) < full, 15.0
	)
	assert_true(bitten, "it bit: %s" % [states_of(monster)])
	assert_true(is_instance_valid(player))


func test_three_hunt_one_player_from_close_by() -> void:
	var pack: Array[Monster] = []
	for index: int in 3:
		pack.append(blind(OPEN + Vector2(index * 2.5 - 2.5, 0)))
	person(OPEN + Vector2(0, -3.5))
	await pass_time(6.0)
	var bites: int = 0
	var furthest: float = 0.0
	for tick: int in 360:
		await get_tree().physics_frame
		for monster: Monster in pack:
			if monster.state == Id.HUNT:
				furthest = maxf(furthest, offset_of(monster).distance_to(OPEN + Vector2(0, -3.5)))
	for monster: Monster in pack:
		bites += states_of(monster).count(Id.STRIKE)
	gut.p("Three blind ones: %d strikes, hunting no further off than %.1f m" % [bites, furthest])
	assert_gt(bites, 1)
	assert_lt(furthest, 5.5, "none loses them by standing too far off")


func test_it_loses_who_slips_away_and_gives_up() -> void:
	var monster: Monster = blind(OPEN)
	var player: Player = person(OPEN + Vector2(0, -3.0))
	assert_true(await until(func() -> bool: return monster.state == Id.HUNT, 4.0), "it hunts")
	put(player, OPEN + Vector2(0, -20.0))
	assert_true(await until(func() -> bool: return monster.state == Id.INVESTIGATE, 4.0), "lost")
	assert_true(await until(func() -> bool: return monster.state == Id.ROAM, 30.0), "given up")


func test_a_lure_comes_before_the_shot_that_rang_it() -> void:
	var monster: Monster = blind(OPEN)
	await pass_time(0.5)
	sound(&"rifle_fire", 150.0, OPEN + Vector2(40, 40))
	await pass_time(0.3)
	assert_eq(monster.state_aux, Percept.Kind.THREAT)
	sound(&"impact_tin", 120.0, TestFarm.BARN + Vector2(7.2, 0), 1.5)
	await pass_time(0.3)
	sound(&"rifle_fire", 150.0, OPEN + Vector2(40, 40))
	assert_true(await until(func() -> bool:
		return offset_of(monster).distance_to(TestFarm.BARN) < 12.0, 15.0), "to the barn")
