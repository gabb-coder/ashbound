extends StoryLevelCase
## What can be done at Cold Acre and on the ledge, in the real level: the
## coat, the note and the box, each once by whoever holds E; tin that rings;
## and the roof that bangs by itself.

const FARM: Vector3 = Vector3(-620.0, 14.0, -600.0)
const BARN_WALL: Vector3 = Vector3(-622.0, 16.0, -576.5)
const TIN_SOUND: SoundSet = preload("res://src/audio/sets/impact_tin.tres")
## Taken hold of again: so long after letting go, s; by when it is heard, s;
## how long to wait from one thing to the next, s; and how long E is hammered on, s.
const GAPS: Array[float] = [0.0, 0.1, 0.4]
const HEARD_AGAIN_IN: float = 0.4
const QUIET_AFTER: float = 2.7
const HAMMERED_FOR: float = 4.0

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
	_hold(&"look.coat", 1.5)
	assert_eq(_heard.count(&"coat_cloth"), 1, "it begins as the hands do")
	assert_eq(Story.state.flag(&"coat"), &"unseen")
	_complete(&"look.coat")
	assert_eq(Story.state.flag(&"coat"), &"seen")
	assert_eq(_heard.count(&"coat_cloth"), 1, "and is over with them")
	assert_false(_is_open(&"look.coat"))


func test_what_takes_long_is_heard_for_as_long() -> void:
	_begin(&"uphill")
	_hold(&"dress.supply", 3.0)
	_hold(&"dress.supply", 3.0, [ME, 77])
	assert_eq(_heard.count(&"dress_wound"), 1, "whoever joins in begins nothing anew")
	await wait_seconds(1.7)
	assert_eq(_heard.count(&"dress_wound"), 2, "another strip")
	_let_go(&"dress.supply")
	await wait_seconds(1.6)
	assert_eq(_heard.count(&"dress_wound"), 2, "nobody is at it")


func test_who_lets_go_is_not_heard_to_the_end_nor_by_tapping() -> void:
	_begin(&"marks")
	var cut: Array[StringName] = []
	var note_cut: Callable = func(sound: SoundSet, _at: Vector3) -> void: cut.append(sound.id)
	EventBus.noise_cut.connect(note_cut)
	for tap: int in 3:
		_hold(&"read.tag", 1.0)
		_let_go(&"read.tag")
	EventBus.noise_cut.disconnect(note_cut)
	assert_eq(_heard.count(&"note_paper"), 1, "tapping E is no louder")
	assert_has(cut, &"note_paper")


## E hammered on for seconds is heard less and less often, not as a rattle.
func test_hammering_on_e_does_not_rattle() -> void:
	_begin(&"marks")
	await wait_seconds(QUIET_AFTER)
	_heard.clear()
	var until: int = Time.get_ticks_msec() + roundi(HAMMERED_FOR * 1000.0)
	while Time.get_ticks_msec() < until:
		_hold(&"look.coat", _level.get_holdable(&"look.coat").seconds)
		await wait_seconds(0.08)
		_let_go(&"look.coat")
		await wait_seconds(0.08)
	assert_between(_heard.count(&"coat_cloth"), 2, 5)


## A tap by mistake, and then the hold that was meant, in the time it takes.
func test_who_takes_hold_again_is_heard_nearly_at_once() -> void:
	_begin(&"marks")
	var sounds: Dictionary[StringName, StringName] = {
		&"look.coat": &"coat_cloth", &"read.tag": &"note_paper",
	}
	for id: StringName in sounds:
		for gap: float in GAPS:
			await wait_seconds(QUIET_AFTER)
			_heard.clear()
			_hold(id, _level.get_holdable(id).seconds)
			await wait_seconds(0.15)
			_let_go(id)
			if gap > 0.0:
				await wait_seconds(gap)
			_hold(id, _level.get_holdable(id).seconds)
			await wait_seconds(HEARD_AGAIN_IN)
			assert_eq(_heard.count(sounds[id]), 2, "%s, again after %.1f s" % [id, gap])
			_let_go(id)


func test_the_note_can_be_read_from_a_little_way_off() -> void:
	var paper: StandardMaterial3D = load("res://src/story/props/materials/note_paper.tres")
	assert_true(paper.albedo_texture.get_image().has_mipmaps(), "or its writing glitters")


func test_the_note_read_in_its_time_is_left_to_the_story_to_print() -> void:
	_begin(&"marks")
	_complete(&"read.tag")
	assert_eq(Story.state.flag(&"note.tag"), &"read")
	Story.change({StoryState.STEP: &"note"})
	Story.play_line(&"note_walking", NetManager.session_time() + 0.6)
	await wait_seconds(2.0)
	assert_eq(_printed.count(&"note_walking"), 1, "the story was first")


## Not while the printer is busy with it. The prompt would only mislead.
func test_the_note_cannot_be_read_while_the_story_reads_it_out() -> void:
	for step: StringName in [&"house", &"tile_yard", &"marks", &"wind"]:
		_begin(step)
		assert_true(_is_open(&"read.tag"), step)
	_begin(&"note")
	assert_false(_is_open(&"read.tag"))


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


## Read before its time, or while the last of a hunted crew's lines are still
## to come: a line of the story's is on the strip for as long as it is meant to.
func test_the_readers_own_copy_waits_until_the_story_has_spoken() -> void:
	_begin(&"tile_yard")
	Story.play_line(&"coats_gone", NetManager.session_time())
	await wait_seconds(0.5)
	_complete(&"read.tag")
	await wait_seconds(5.4)
	assert_eq(_printed, [&"coats_gone"] as Array[StringName])
	await wait_seconds(1.0)
	assert_eq(_printed, [&"coats_gone", &"note_walking"] as Array[StringName])


func test_the_readers_own_copy_ends_when_the_story_speaks() -> void:
	_begin(&"tile_yard")
	_complete(&"read.tag")
	await wait_seconds(2.0)
	Story.play_line(&"one_of_them", NetManager.session_time())
	await wait_seconds(8.5)
	assert_eq(_printed, [&"note_walking", &"one_of_them"] as Array[StringName])


func test_the_box_gives_ammunition_to_free_hands_and_dresses_only_the_hurt() -> void:
	_begin(&"uphill")
	assert_true(_is_open(&"ammo.supply"))
	assert_false(_is_open(&"dress.supply"), "nobody is hurt")
	_hold(&"ammo.supply", 2.0)
	assert_eq(_heard.count(&"rifle_mag_in"), 1, "it begins as the hands do")
	_let_go(&"ammo.supply", true)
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
