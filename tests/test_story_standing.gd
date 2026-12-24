extends FarmCase
## Animals that live at a place (StoryStandingPack over a StoryPacks of the
## farm's): put at their spots as somebody comes near, unseen, one at a time;
## taken away and only remembered when everyone is far; never again once
## killed, nor once beaten until everyone has fallen; quiet until they have a
## player; and all of it with the host's own player elsewhere.

const NUMBERS: PackedInt32Array = [7, 8, 9]
const GUEST: int = 2
## North of the farm, out along the open ground.
const OUT: Vector2 = Vector2(0, -1)

var animals: StoryPacks
var standing: StoryStandingPack
var status: Dictionary[int, StringName] = {}


func before_each() -> void:
	await super()
	status = {}
	animals = StoryPacks.new()
	animals.packs = farm
	animals.report = func(number: int, what: StringName) -> void: status[number] = what
	animals.status_of = func(number: int) -> StringName: return status.get(number, &"unmet")
	add_child_autofree(animals)
	standing = StoryStandingPack.new()
	standing.numbers = NUMBERS
	standing.animals = animals
	standing.settings.look_seconds = 0.05
	add_child_autofree(standing)
	standing.start()


func test_they_stand_there_once_somebody_comes_and_not_before() -> void:
	var player: Player = person(OUT * 300.0)
	await pass_time(0.5)
	assert_eq(_here(), 0, "300 m off")
	put(player, OUT * 20.0)
	await pass_time(0.5)
	assert_eq(_here(), 0, "nor beside somebody who was never far")
	put(player, OUT * 200.0)
	await pass_time(0.5)
	assert_eq(_here(), 3)
	for index: int in NUMBERS.size():
		var monster: Monster = animals.get_animal(NUMBERS[index])
		assert_eq(monster.roster_number, NUMBERS[index])
		assert_eq(monster.kind, MonsterKinds.FETCHER_BLIND)
		assert_lt(offset_of(monster).distance_to(DENS[index]), 1.0)
	assert_true(animals.is_quiet(), "nobody called them")
	assert_eq(status, {} as Dictionary[int, StringName], "nor has met them")


func test_one_in_plain_view_from_near_is_waited_with() -> void:
	# On the open ground to the south, looking over the yard's low wall.
	var player: Player = person(Vector2(-4, 75))
	await pass_time(0.5)
	assert_lt(_here(), 3, "it does not appear before somebody's eyes")
	put(player, Vector2(-4, 160))
	await pass_time(0.5)
	assert_eq(_here(), 3)


func test_they_are_taken_away_and_come_back_as_they_were() -> void:
	var player: Player = person(OUT * 200.0)
	await pass_time(0.5)
	put(player, OUT * 345.0)
	await pass_time(0.3)
	assert_eq(_here(), 3, "between the two distances nothing changes")
	put(player, OUT * 380.0)
	await pass_time(0.3)
	assert_eq(_here(), 0)
	assert_eq(farm.minds.members().size(), 0)
	assert_eq(status, {} as Dictionary[int, StringName], "nothing has become of them")
	put(player, OUT * 240.0)
	await pass_time(0.5)
	assert_eq(_here(), 3)


func test_the_killed_and_the_beaten_do_not_stand_again() -> void:
	person(OUT * 200.0)
	await pass_time(0.5)
	var killed: Monster = animals.get_animal(7)
	Combat.damage_target(killed.get_target_id(), 1000.0, &"body", HOST)
	var beaten: Monster = animals.get_animal(8)
	beaten.give_up()
	beaten.set_state(Id.YIELD, Vector3.ZERO, MonsterStateId.YIELD_LYING)
	await pass_time(1.0)
	assert_eq(status.get(7), StoryPacks.KILLED)
	assert_eq(status.get(8), StoryPacks.HOME)
	assert_eq(_here(), 1)
	standing.bring_back()
	await pass_time(0.5)
	assert_not_null(animals.get_animal(8), "healed, after everyone fell")
	assert_eq(animals.get_animal(8).damageable.health, kind.max_health)
	assert_null(animals.get_animal(7), "the dead stay dead")


## The checkpoint is nearer than any may appear, and looks into the yard.
func test_the_beaten_stay_beaten_when_they_stagger_after() -> void:
	person(OUT * 200.0)
	await pass_time(0.5)
	# As the story's director does.
	animals.gave_up.connect(func(number: int) -> void: status[number] = StoryPacks.HOME)
	var beaten: Monster = animals.get_animal(8)
	beaten.give_up()
	beaten.set_state(Id.STAGGER)
	assert_eq(status.get(8), StoryPacks.HOME, "the last round's stagger does not undo it")


func test_starting_over_puts_them_back_whoever_is_near_or_looks() -> void:
	var player: Player = person(OUT * 200.0)
	await pass_time(0.5)
	Combat.damage_target(animals.get_animal(7).get_target_id(), 1000.0, &"body", HOST)
	animals.get_animal(8).give_up()
	animals.get_animal(8).set_state(Id.YIELD)
	animals.get_animal(9).set_state(Id.INVESTIGATE, TestFarm.ground_at(Vector2(30, 40)))
	await pass_time(1.5)
	put(player, Vector2(-4, 30))
	animals.send_home_all()
	standing.bring_back()
	await pass_time(0.5)
	assert_gt(offset_of(animals.get_animal(9)).distance_to(DENS[2]), 1.0, "it only walks home")
	standing.start_over()
	assert_true(standing.is_starting_over())
	await pass_time(0.1)
	assert_false(standing.is_starting_over())
	assert_eq(_here(), 2 if animals.get_animal(7) == null else 3)
	for number: int in [8, 9]:
		var monster: Monster = animals.get_animal(number)
		assert_lt(offset_of(monster).distance_to(DENS[number - 7]), 1.0, "%d at its spot" % number)
		assert_eq(monster.damageable.health, kind.max_health)
		assert_false(monster.has_given_up())
	assert_eq(status.get(7), StoryPacks.KILLED)
	assert_true(animals.is_quiet())


## A scene made anew with the crew already at the farm: its map comes later.
func test_starting_over_waits_for_the_places_map() -> void:
	person(Vector2(-4, 30))
	var ready_baker: NavBaker = farm.baker
	farm.baker = NavBaker.new()
	standing.start_over()
	await pass_time(0.3)
	assert_eq(_here(), 0)
	farm.baker.free()
	farm.baker = ready_baker
	await pass_time(0.1)
	assert_eq(_here(), 3)


func test_starting_over_while_stopped_does_nothing() -> void:
	standing.stop()
	person(Vector2(-4, 30))
	standing.start_over()
	assert_false(standing.is_starting_over())
	await pass_time(0.3)
	assert_eq(_here(), 0)


## Ground is made in its turn, not all at once as one is put there.
func test_none_stands_before_there_is_ground_under_it() -> void:
	manager.set_process(false)
	manager.set_physics_process(false)
	for coord: Vector2i in manager._chunks.keys():
		manager._drop_chunk(coord)
	person(OUT * 200.0)
	await pass_time(0.5)
	assert_eq(_here(), 0)
	manager.set_process(true)
	assert_true(await until(func() -> bool: return _here() == 3, 3.0))
	for number: int in NUMBERS:
		var at: Vector3 = animals.get_animal(number).get_world_position()
		assert_true(manager.has_chunk(TerrainSettings.chunk_at(at.x, at.z)))


func test_it_is_quiet_until_they_have_a_player() -> void:
	var player: Player = person(OUT * 200.0)
	await pass_time(0.5)
	sound(&"impact_tin", 120.0, TestFarm.BARN + Vector2(7, 0.5), 1.5)
	var digging: bool = await until(func() -> bool:
		return Array(NUMBERS).all(func(number: int) -> bool:
			return animals.get_animal(number).state == Id.DIG), 25.0)
	assert_true(digging, "all three go and dig")
	assert_true(animals.is_quiet())
	var one: Monster = animals.get_animal(9)
	assert_true(await until(func() -> bool:
		return one.state_aux == MonsterStateId.DIG_DIGGING, 10.0))
	put(player, offset_of(one) + Vector2(3, 0))
	assert_true(await until(func() -> bool: return not animals.is_quiet(), 3.0), "now it is not")
	# They dig side by side: another may be the one to notice.
	assert_true(status.values().has(StoryPacks.MET), "and is met")


func test_the_host_may_be_in_the_yard_while_a_guest_is_at_the_farm() -> void:
	move_origin(Vector3.ZERO)
	WorldOrigin.reset()
	level.global_position = WorldOrigin.to_local(TestFarm.middle())
	GameState.set_player_position(HOST, Vector3.ZERO)
	add_teammate(GUEST, TestFarm.ground_at(OUT * 200.0))
	person(-TestFarm.AT)
	person(OUT * 200.0, GUEST)
	await pass_time(0.5)
	assert_eq(_here(), 3)
	sound(&"impact_tin", 120.0, TestFarm.BARN + Vector2(7, 0.5), 1.5)
	await pass_time(4.0)
	for number: int in NUMBERS:
		var monster: Monster = animals.get_animal(number)
		var at: Vector3 = monster.get_world_position()
		assert_almost_eq(at.y, GroundFixtures.ground(SEED).ground_height(at.x, at.z), 0.05)
		assert_gt(offset_of(monster).distance_to(DENS[number - 7]), 3.0, "%d walks" % number)


func test_stopped_none_is_put_there() -> void:
	standing.stop()
	person(OUT * 200.0)
	await pass_time(0.5)
	assert_eq(_here(), 0)


func _here() -> int:
	return Array(NUMBERS).filter(
		func(number: int) -> bool: return animals.get_animal(number) != null
	).size()
