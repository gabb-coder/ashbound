extends StoryDirectorCase
## StoryDirector and who there is: near and looking, living and dead, late
## and gone; everyone falling; and what is counted.

const BY_THE_SLEDGE: Vector3 = Vector3(-1.0, 0.0, 26.0)


func test_the_walk_in_ends_with_whoever_gets_there() -> void:
	_player(HOST, FAR_OFF)
	_play_for(5.0)
	assert_eq(Story.state.flag(&"step"), &"walk_in")
	_player(LATE, BY_THE_SLEDGE)
	_tick()
	assert_eq(Story.state.flag(&"step"), &"lid_two", "a late one counts at once")


func test_the_dead_are_nowhere_and_the_downed_are_where_they_lie() -> void:
	_player(HOST, FAR_OFF)
	_player(LATE, BY_THE_SLEDGE)
	_set_condition(LATE, PlayerCondition.Kind.DEAD)
	_play_for(5.0)
	assert_eq(Story.state.flag(&"step"), &"walk_in")
	_set_condition(LATE, PlayerCondition.Kind.DOWNED)
	_tick()
	assert_eq(Story.state.flag(&"step"), &"lid_two")


func test_one_who_has_left_nears_nothing() -> void:
	_player(HOST, FAR_OFF)
	var gone: Player = _player(LATE, BY_THE_SLEDGE)
	gone.get_parent().remove_child(gone)
	_play_for(5.0)
	assert_eq(Story.state.flag(&"step"), &"walk_in")


func test_nearness_is_told_of_every_place() -> void:
	_player(HOST, BY_THE_SLEDGE)
	var facts: StoryFacts = StoryFacts.new()
	StoryDirectorWatch.new(director, load(StoryDirector.DIRECTION_PATH % &"ch1")).fill(facts)
	assert_almost_eq(facts.near[&"sledge"], 12.0, 0.01)
	assert_eq(facts.near.size(), PLACES.size())


func test_peg_falls_when_a_living_player_looks_her_way() -> void:
	var host: Player = _player(HOST, Vector3(-20.0, 0.0, -30.0))
	host.rotation.y = PI * 0.5
	_go_to_peg()
	_play_for(12.0)
	assert_does_not_have(fired, &"peg_falls", "quiet, and nobody looks")
	var late: Player = _player(LATE, Vector3(-10.0, 0.0, -20.0))
	_face(late, PLACES[&"peg"])
	_set_condition(LATE, PlayerCondition.Kind.DEAD)
	_play_for(1.0)
	assert_does_not_have(fired, &"peg_falls", "the dead see nothing")
	_set_condition(LATE, PlayerCondition.Kind.ALIVE)
	_play_for(1.0)
	assert_has(fired, &"peg_falls")


func test_peg_is_not_seen_through_a_wall_nor_from_far_off() -> void:
	var host: Player = _player(HOST, Vector3(-4.0, 0.0, -10.0))
	_face(host, PLACES[&"peg"])
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(16.0, 3.0, 1.0)
	wall.add_child(shape)
	wall.position = Vector3(0.0, 1.5, -24.0)
	wall.collision_layer = PhysicsLayers.WORLD
	add_child_autofree(wall)
	await wait_physics_frames(2)
	assert_false(_sees_peg(), "through the wall")
	wall.collision_layer = 0
	await wait_physics_frames(2)
	assert_true(_sees_peg(), "in the open")
	host.global_position.z = -28.0 + 61.0
	assert_false(_sees_peg(), "from far off")


func test_when_everyone_has_fallen_the_animals_go_and_the_lid_comes_off() -> void:
	_player(HOST, BY_THE_SLEDGE)
	_player(FRIEND, BY_THE_SLEDGE)
	assert_true(_play_until(&"vent.two", &"set"))
	Story.change({&"vent.two.packed": 0.4})
	_play_for(2.0)
	_set_condition(HOST, PlayerCondition.Kind.DOWNED)
	_play_for(1.0)
	assert_eq(packs.times_sent_home, 0, "one is still up")
	_set_condition(FRIEND, PlayerCondition.Kind.DOWNED)
	is_working = false
	_play_for(1.0)
	assert_eq(packs.times_sent_home, 1)
	assert_eq(Story.state.flag(&"vent.two"), &"open")
	assert_eq(Story.state.flag(&"vent.two.lid"), &"")
	assert_eq(Story.state.get_value(&"vent.two.packed"), 0.4)
	_set_condition(HOST, PlayerCondition.Kind.DEAD)
	_play_for(1.0)
	assert_eq(packs.times_sent_home, 1, "once each time")
	_set_condition(HOST, PlayerCondition.Kind.ALIVE)
	_play_for(20.0)
	assert_eq(Story.state.flag(&"step"), &"lid_two", "the job is still to be done")
	assert_eq(packs.calls.size(), 1, "and brings nothing until it is taken up")
	is_working = true
	assert_true(_play_to(&"end_card"))
	assert_eq(packs.calls.size(), 4, "its fight came again")
	assert_eq(said.count(&"heard_that"), 1)


func test_a_sealed_vent_stays_sealed_when_everyone_falls() -> void:
	_player(HOST, BY_THE_SLEDGE)
	packs.fight_seconds = 60.0
	assert_true(_play_until(&"vent.two", &"lidded"))
	_set_condition(HOST, PlayerCondition.Kind.DOWNED)
	_play_for(16.0)
	assert_eq(Story.state.flag(&"vent.two"), &"lidded")
	assert_eq(Story.state.flag(&"step"), &"lid_two", "it is not quiet to someone lying there")
	_set_condition(HOST, PlayerCondition.Kind.ALIVE)
	_play_for(1.0)
	assert_eq(Story.state.flag(&"step"), &"lid_two")
	_play_for(2.0)
	assert_eq(Story.state.flag(&"step"), &"lid_five", "nothing is left to wait for")


func test_animals_sent_home_were_not_beaten() -> void:
	_player(HOST, BY_THE_SLEDGE)
	assert_true(_play_until(&"vent.two", &"set"))
	_play_for(1.0)
	Story.change({&"fetcher.4": &"home", &"fetcher.5": &"killed"})
	_set_condition(HOST, PlayerCondition.Kind.DEAD)
	_tick()
	assert_eq(Story.state.flag(&"fetcher.4"), &"met", "healed, and home no longer")
	assert_eq(Story.state.flag(&"fetcher.5"), &"killed", "for good")


func test_nothing_ordinary_is_printed_to_a_crew_that_has_all_fallen() -> void:
	_player(HOST, FAR_OFF)
	_set_condition(HOST, PlayerCondition.Kind.DOWNED)
	_play_for(20.0)
	assert_eq(said, [] as Array[StringName])
	_set_condition(HOST, PlayerCondition.Kind.ALIVE)
	_play_for(1.0)
	assert_eq(said, [&"rim_station"] as Array[StringName])


func test_a_scene_with_nobody_in_it_yet_has_not_fallen() -> void:
	_play_for(1.0)
	assert_eq(packs.times_sent_home, 0)


func test_counts_who_fell_and_which_men_were_knocked_down() -> void:
	_player(HOST, FAR_OFF)
	_tick()
	EventBus.player_died.emit(HOST)
	EventBus.player_died.emit(HOST)
	assert_eq(Story.state.count(&"crew.fallen"), 2)
	EventBus.enemy_killed.emit(77, HOST, Vector3(0.0, 0.0, -10.0))
	EventBus.enemy_killed.emit(78, HOST, Vector3(4.0, 0.0, -20.0))
	EventBus.enemy_killed.emit(77, FRIEND, Vector3(0.0, 0.0, -10.0))
	EventBus.enemy_killed.emit(79, 0, Vector3(-4.0, 0.0, -28.0))
	EventBus.enemy_killed.emit(80, HOST, Vector3(20.0, 0.0, 0.0))
	assert_eq(Story.state.count(&"knocked.corrie"), 2)
	assert_eq(Story.state.count(&"knocked.tam"), 1)
	assert_eq(Story.state.count(&"knocked.peg"), 0, "she fell by herself")
	GameState.world_kind = GameState.WorldKind.FREE
	EventBus.player_died.emit(HOST)
	EventBus.enemy_killed.emit(77, HOST, Vector3(0.0, 0.0, -10.0))
	assert_eq(Story.state.count(&"crew.fallen"), 2)
	assert_eq(Story.state.count(&"knocked.corrie"), 2)


func test_an_animal_shot_beside_a_man_is_not_the_man() -> void:
	_player(HOST, FAR_OFF)
	_tick()
	var animal: Monster = autofree(MonsterKinds.scene_of(&"ashmaw").instantiate())
	Combat.enemies._roster._monsters[77] = animal
	EventBus.enemy_killed.emit(77, HOST, Vector3(0.0, 0.0, -10.0))
	Combat.enemies._roster._monsters.erase(77)
	assert_eq(Story.state.count(&"knocked.corrie"), 0)
	EventBus.enemy_killed.emit(77, HOST, Vector3(0.0, 0.0, -10.0))
	assert_eq(Story.state.count(&"knocked.corrie"), 1)


## On a peer that is not the host, or has lost it.
func test_a_guests_director_does_nothing() -> void:
	_player(HOST, FAR_OFF)
	_tick()
	assert_true(director.is_in_charge())
	var api: SceneMultiplayer = SceneMultiplayer.new()
	api.multiplayer_peer = null
	var path: NodePath = _level.get_path()
	get_tree().set_multiplayer(api, path)
	assert_false(director.is_in_charge())
	EventBus.player_died.emit(HOST)
	EventBus.enemy_killed.emit(77, HOST, Vector3(0.0, 0.0, -10.0))
	get_tree().set_multiplayer(null, path)
	assert_eq(Story.state.count(&"crew.fallen"), 0)
	assert_eq(Story.state.count(&"knocked.corrie"), 0)


## A drone each of these men is stands where the settings say, in the yard.
func test_the_men_stand_where_the_yard_has_its_drones() -> void:
	var settings: StoryDirectorSettings = load(StoryDirector.DIRECTION_PATH % &"ch1")
	var yard: Node3D = (load("res://src/world/sandbox.tscn") as PackedScene).instantiate()
	var drones: Array[Vector3] = []
	for drone: String in ["DummyNear", "DummyFar", "DummyBehindWall"]:
		drones.append((yard.get_node(drone) as Node3D).position)
	yard.free()
	for man: StringName in settings.men:
		assert_has(drones, settings.men[man], man)
	assert_eq(settings.men.size(), 3)


## With all that comes before it over.
func _go_to_peg() -> void:
	for cue: StringName in [&"clang", &"pack_two", &"stone", &"grave", &"pack_six"]:
		Story.change({StoryCue.flag_key(cue): StoryCue.FIRED})
	Story.change({
		&"step": &"peg", &"step.entered": &"peg", &"step.at": now,
		&"vent.two": &"lidded", &"vent.five": &"lidded", &"vent.six": &"lidded",
	})


func _sees_peg() -> bool:
	var facts: StoryFacts = StoryFacts.new()
	StoryDirectorWatch.new(director, load(StoryDirector.DIRECTION_PATH % &"ch1")).fill(facts)
	return facts.in_view[&"peg"]
