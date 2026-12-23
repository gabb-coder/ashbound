extends StoryDirectorCase
## StoryDirector: the chapter played from start to end card in a level of
## stand-ins, and what each cue sets off there.

const ARCH: PackedInt32Array = [1, 2, 3]
const EAST: PackedInt32Array = [4, 5, 6]
const NORTH_DEN: int = 1
const EAST_DEN: int = 0


func _crew_at_the_sledge() -> Player:
	return _player(HOST, PLACES[&"sledge"] + Vector3(2.0, 0.0, 0.0))


func test_plays_from_start_to_end_card_and_answers_every_cue_once() -> void:
	walker = _player(HOST, Vector3(-10.0, 0.0, 100.0))
	assert_true(_play_to(&"end_card"), "stopped at %s" % Story.state.flag(&"step"))
	_play_for(5.0)
	assert_eq(steps, STEP_ORDER.slice(1), "each step once, in order")
	for cue: StoryCue in chapter.cues:
		assert_eq(fired.count(cue.id), 1, cue.id)
	assert_eq(said.size(), chapter.lines.size(), "%s" % [said])
	for line: StoryLine in chapter.lines:
		assert_eq(said.count(line.id), 1, line.id)
	assert_eq(packs.calls.size(), 3)
	assert_eq(Story.state.flag(&"peg"), &"down")


func test_no_pack_is_called_before_its_lid_is_on() -> void:
	_crew_at_the_sledge()
	is_working = false
	assert_true(_play_to(&"lid_two"))
	_play_for(120.0)
	assert_eq(packs.calls.size(), 0, "two minutes of nobody touching a lid")
	is_working = true
	assert_true(_play_until(&"vent.two", &"set"))
	assert_eq(packs.calls.size(), 1, "in the very tick the lid is on")
	assert_true(_play_to(&"lid_six"))
	is_working = false
	_play_for(120.0)
	assert_eq(packs.calls.size(), 1, "none for Five, none for Six yet")
	is_working = true
	assert_true(_play_until(&"vent.six", &"set"))
	assert_eq(packs.calls.size(), 3)


func test_each_pack_is_called_to_its_vent_from_its_den() -> void:
	_crew_at_the_sledge()
	assert_true(_play_to(&"peg"))
	assert_eq(packs.calls[0].slice(0, 5), [NORTH_DEN, PLACES[&"vent.two"], ARCH, 1.0, 0.0])
	assert_eq(packs.calls[1].slice(0, 5), [EAST_DEN, PLACES[&"vent.six"], EAST, 1.0, 0.0])
	assert_eq(packs.calls[2].slice(0, 5), [NORTH_DEN, PLACES[&"vent.six"], ARCH, 0.75, 25.0])


func test_a_pack_is_called_to_the_canonical_place_wherever_the_origin_is() -> void:
	WorldOrigin.offset = Vector3i(600, 0, -40)
	for place: Node3D in get_tree().get_nodes_in_group(&"story_place"):
		place.position = WorldOrigin.to_local(place.position)
	_crew_at_the_sledge()
	assert_true(_play_until(&"vent.two", &"set"))
	assert_eq(packs.calls[0][1], PLACES[&"vent.two"])


func test_a_fight_holds_the_step_and_ordinary_lines_until_it_is_over() -> void:
	_crew_at_the_sledge()
	packs.fight_seconds = 60.0
	assert_true(_play_until(&"vent.two", &"set"))
	var set_at: float = now
	assert_true(_play_to(&"lid_five"))
	assert_gt(now - set_at, 60.0)
	assert_true(_play_to(&"lid_six"))
	assert_true(_play_until(&"vent.six", &"set"))
	var six_at: float = now
	assert_true(_play_to(&"peg"))
	assert_gt(now - six_at, 25.0 + 60.0, "the late three are waited for")


func test_the_first_animal_to_turn_is_spoken_of_as_it_turns() -> void:
	_crew_at_the_sledge()
	assert_true(_play_until(&"vent.two", &"set"))
	_play_for(1.0)
	assert_eq(Story.state.flag(&"fetcher.1"), &"met")
	assert_true(_play_until(&"fetcher.1", &"home"))
	_play_for(TICK)
	assert_has(fired, &"first_turn")


func test_one_taken_away_that_nobody_beat_is_not_home() -> void:
	_crew_at_the_sledge()
	_tick()
	packs.report.call(2, StoryPacks.MET)
	packs.report.call(2, StoryPacks.HOME)
	assert_eq(Story.state.flag(&"fetcher.2"), &"met")
	packs.report.call(2, StoryPacks.KILLED)
	assert_eq(Story.state.flag(&"fetcher.2"), &"killed")


func test_peg_never_falling_does_not_hold_the_chapter_up() -> void:
	_crew_at_the_sledge()
	peg.works = false
	assert_true(_play_to(&"end_card"))


## An animal that had lost the crew finds them again while Peg falls.
func test_a_fight_as_peg_falls_is_over_before_the_end_card() -> void:
	_crew_at_the_sledge()
	assert_true(_play_until(&"cue.peg_falls", &"fired"))
	packs.fight_seconds = 60.0
	packs.call_pack(EAST_DEN, PLACES[&"peg"], [4])
	_play_for(59.0)
	assert_eq(Story.state.flag(&"step"), &"peg", "nobody can fight behind the end card")
	assert_does_not_have(said, &"good_reading")
	assert_true(_play_to(&"end_card", 20.0))
	assert_has(said, &"good_reading", "and Pask has his word first")


func test_a_fight_without_end_is_ended_with_the_chapter() -> void:
	_crew_at_the_sledge()
	assert_true(_play_until(&"cue.peg_falls", &"fired"))
	packs.fight_seconds = 10000.0
	packs.call_pack(EAST_DEN, PLACES[&"peg"], [4])
	assert_true(_play_to(&"end_card", 125.0))
	assert_eq(packs.times_sent_home, 1)
	_play_for(20.0)
	assert_does_not_have(said, &"good_reading", "nobody would read it behind the card")
	assert_eq(Story.state.flag(&"line.good_reading"), &"said", "nor whoever plays on")


func test_a_yard_with_nothing_in_it_still_ends() -> void:
	for place: Node in get_tree().get_nodes_in_group(&"story_place"):
		if place.get_meta(&"place_id") != &"sledge":
			place.remove_from_group(&"story_place")
	_crew_at_the_sledge()
	assert_true(_play_to(&"end_card"))
	assert_eq(packs.calls.size(), 0)


func test_a_chapter_without_direction_is_left_alone() -> void:
	Story.state = StoryState.new_story(&"ch9")
	_play_for(1.0)
	assert_eq(Story.state.revision, 0)


func test_free_roam_and_guests_are_left_alone() -> void:
	assert_true(director.is_in_charge())
	GameState.world_kind = GameState.WorldKind.FREE
	assert_false(director.is_in_charge())
	director.set_physics_process(true)
	await wait_physics_frames(3)
	assert_eq(Story.state.revision, 0)
	GameState.world_kind = GameState.WorldKind.STORY
	await wait_physics_frames(3)
	assert_gt(Story.state.revision, 0, "and it does run by itself")


## The scene a guest had goes at the end of the frame its session ends in.
func test_stands_by_as_a_session_ends() -> void:
	director.set_physics_process(true)
	EventBus.session_ended.emit(NetManager.END_HOST_DISCONNECTED)
	await wait_physics_frames(1)
	assert_eq(Story.state.revision, 0)
	await wait_physics_frames(4)
	assert_gt(Story.state.revision, 0)
