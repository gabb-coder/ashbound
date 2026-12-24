extends StoryLevelCase
## What can be done at Cold Acre and on the ledge, in the real level: the
## coat, the note and the box, each once by whoever holds E; tin that rings;
## and the roof that bangs by itself.

const FARM: Vector3 = Vector3(-620.0, 14.0, -600.0)
const BARN_WALL: Vector3 = Vector3(-622.0, 16.0, -576.5)
const TIN_SOUND: SoundSet = preload("res://src/audio/sets/impact_tin.tres")

var _printed: Array[StringName] = []


func before_each() -> void:
	super()
	_printed.clear()
	EventBus.story_line_started.connect(_note_line)


func after_each() -> void:
	EventBus.story_line_started.disconnect(_note_line)
	super()


func _note_line(line: StringName, _starts_at: float) -> void:
	_printed.append(line)


func _is_open(id: StringName) -> bool:
	return (_level.get_holdable(id).is_open_to as Callable).call(ME)


func _begin(step: StringName) -> void:
	Story.change({
		StoryState.CHAPTER: &"ch2", StoryState.STEP: step, &"note.tag": &"unread",
		&"coat": &"unseen", &"tin": &"silent",
	})


func _ring(at: Vector3) -> void:
	Sounds.make(TIN_SOUND, at, 1.0, 0, "a test")


func test_each_is_where_the_chapter_has_it() -> void:
	var places: ChapterPlaces = load("res://src/story/content/ch2/places.tres")
	var things: Dictionary[StringName, String] = {
		&"farm": "ColdAcre", &"coat": "ColdAcre/Coat", &"supply": "FieldMen/SupplyBox",
		&"man.tag": "FieldMen/Note",
	}
	for id: StringName in things:
		var at: Vector3 = WorldOrigin.to_world((_level.get_node(things[id]) as Node3D).global_position)
		assert_lt(at.distance_to(places.at[id]), 0.05, id)
	var sheet: Vector3 = (_level.get_node("ColdAcre/LooseSheet") as Node3D).global_position
	var place: Vector3 = places.at[&"loose_sheet"]
	assert_lt(Vector2(sheet.x - place.x, sheet.z - place.z).length(), 2.0)


func test_in_chapter_one_there_is_nothing_to_look_at_and_tin_is_only_tin() -> void:
	assert_false(_is_open(&"look.coat"))
	assert_false(_is_open(&"read.tag"))
	var before: Dictionary = Story.state.values.duplicate()
	_ring(BARN_WALL)
	assert_eq(Story.state.values, before)


func test_the_coat_is_looked_at_once() -> void:
	_begin(&"tile_yard")
	assert_true(_is_open(&"look.coat"))
	assert_eq(_level.get_holdable(&"look.coat").seconds, 1.5)
	_complete(&"look.coat")
	assert_eq(Story.state.flag(&"coat"), &"seen")
	assert_eq(_heard.count(&"coat_cloth"), 1)
	assert_false(_is_open(&"look.coat"))


func test_the_note_read_in_its_time_is_left_to_the_story_to_print() -> void:
	_begin(&"marks")
	_complete(&"read.tag")
	assert_eq(Story.state.flag(&"note.tag"), &"read")
	await wait_seconds(2.0)
	assert_eq(_printed.size(), 0)
	assert_true(_is_open(&"read.tag"), "it can be read again")


func test_read_again_it_is_printed_for_the_reader_alone() -> void:
	_begin(&"wind")
	Story.change({&"note.tag": &"read"})
	_complete(&"read.tag", [77])
	await wait_seconds(1.8)
	assert_eq(_printed.size(), 0, "somebody else read it")
	_complete(&"read.tag")
	await wait_seconds(1.8)
	assert_eq(_printed, [&"note_walking"] as Array[StringName])
	await wait_seconds(5.0)
	assert_eq(_printed, [&"note_walking", &"note_seven"] as Array[StringName])


func test_read_before_its_time_it_is_not_printed_twice() -> void:
	_begin(&"house")
	_complete(&"read.tag")
	assert_eq(Story.state.flag(&"note.tag"), &"read")
	Story.play_line(&"note_walking", NetManager.session_time())
	await wait_seconds(2.0)
	assert_eq(_printed.count(&"note_walking"), 1, "the story was first")


func test_the_box_gives_ammunition_to_free_hands_and_dresses_only_the_hurt() -> void:
	_begin(&"uphill")
	assert_true(_is_open(&"ammo.supply"))
	assert_false(_is_open(&"dress.supply"), "nobody is hurt")
	_complete(&"ammo.supply")
	assert_eq(_heard.count(&"rifle_mag_in"), 1)
	assert_eq(_level.get_holdable(&"ammo.supply").seconds, 2.0)
	assert_eq(_level.get_holdable(&"dress.supply").seconds, 3.0)
	Combat.player_health.reset()
	assert_true(Combat.player_health.damage(ME, 40.0, FARM, &"bite"))
	assert_true(_is_open(&"dress.supply"))
	Combat.player_health.damage(ME, 1000.0, FARM, &"bite")
	assert_false(_is_open(&"dress.supply"), "not lying down")
	Combat.player_health.reset()


func test_a_round_on_the_farms_tin_rings_once_and_nowhere_else() -> void:
	_begin(&"tile_yard")
	_ring(FARM + Vector3(60.0, 0.0, 0.0))
	assert_eq(Story.state.flag(&"tin"), &"silent", "that was not the farm's")
	Sounds.make(load("res://src/audio/sets/impact_tin_roof.tres"), BARN_WALL, 1.0, 0, "a test")
	assert_eq(Story.state.flag(&"tin"), &"silent", "nobody rang it")
	_ring(BARN_WALL)
	assert_eq(Story.state.flag(&"tin"), &"rung")


func test_the_sheet_bangs_as_its_cue_comes_until_tin_is_rung() -> void:
	_begin(&"tile_yard")
	await wait_seconds(0.2)
	assert_eq(_heard.count(&"impact_tin_loose"), 0)
	var now: float = NetManager.session_time()
	Story.change({&"cue.sheet": StoryCue.FIRED, &"cue.sheet.at": now})
	await wait_seconds(0.2)
	assert_eq(_heard.count(&"impact_tin_loose"), 1)
	# 90 s later, by a story that began that much earlier.
	Story.change({&"cue.sheet.at": now - 89.7})
	await wait_seconds(0.8)
	assert_eq(_heard.count(&"impact_tin_loose"), 2)
	_ring(BARN_WALL)
	Story.change({&"cue.sheet.at": now - 179.0})
	await wait_seconds(1.8)
	assert_eq(_heard.count(&"impact_tin_loose"), 2, "somebody rang tin")


func test_in_the_wind_it_bangs_in_gusts_whatever_became_of_the_tin() -> void:
	_begin(&"note")
	Story.change({
		&"tin": &"rung", &"cue.wind": StoryCue.FIRED, &"cue.wind.at": NetManager.session_time(),
	})
	await wait_seconds(4.0)
	assert_gt(_heard.count(&"impact_tin_roof"), 2)


func test_one_who_comes_in_the_middle_of_it_hears_only_what_is_still_to_come() -> void:
	_begin(&"tile_yard")
	Story.change({
		&"cue.sheet": StoryCue.FIRED, &"cue.sheet.at": NetManager.session_time() - 60.0,
	})
	_enter_yard()
	await wait_seconds(0.4)
	assert_eq(_heard.count(&"impact_tin_loose"), 0)
