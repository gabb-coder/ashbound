extends StoryDirectorCase
## StoryDirector and a second chapter: going on to it in the scene everyone
## is in, being put into a fresh scene in the middle of it, and the animals
## that live at its farm.

const FARM: StringName = &"farm"
const PLACES_ON: ChapterPlaces = preload("res://src/story/content/ch2/places.tres")
const CREW: Array[int] = [HOST, FRIEND, LATE]
const ALL_NUMBERS: Array[int] = [7, 8, 9]

var farm: StubStoryPacks
var standing: StubStandingPack
var _brought: Dictionary[int, Vector3] = {}


func before_each() -> void:
	super()
	_brought.clear()
	EventBus.player_respawned.connect(_note_brought)


func after_each() -> void:
	EventBus.player_respawned.disconnect(_note_brought)
	for peer: int in CREW:
		GameState.remove_player(peer)
	super()


## The yard as in StoryDirectorCase, with the farm's places and animals.
func _put_level() -> void:
	super()
	farm = StubStoryPacks.new()
	farm.name = "FarmAnimals"
	farm.site = FARM
	farm.now = now
	farm._busy_at = now
	_level.add_child(farm)
	standing = StubStandingPack.new()
	standing.animals = farm
	_level.add_child(standing)
	for id: StringName in PLACES_ON.at:
		var place: Node3D = Marker3D.new()
		place.add_to_group(&"story_place")
		place.set_meta(&"place_id", id)
		place.position = PLACES_ON.at[id]
		_level.add_child(place)


func _tick() -> void:
	farm.pass_time(now + TICK)
	super()


func _note_brought(peer_id: int, at: Vector3) -> void:
	_brought[peer_id] = at


## At the end card of Chapter 1, with the director in charge of it.
func _end_first_chapter() -> void:
	Story.change({&"step": &"end_card", &"step.entered": &"end_card", &"step.at": now})
	_tick()


## In the middle of Chapter 2, in a scene where nothing has happened yet.
func _put_into(step: StringName, more: Dictionary = {}) -> void:
	var story: StoryState = StoryChapters.prepared(&"ch2")
	story.apply(story_begun())
	story.apply({&"step": step, &"step.entered": step})
	story.apply(more)
	Story.state = story
	_put_level()


static func story_begun() -> Dictionary:
	return ChapterData.named("ch2").first_step().enter_changes


func test_going_on_brings_everyone_and_begins_the_next_chapter_in_one_tick() -> void:
	_player(HOST, PLACES[&"peg"])
	_player(FRIEND, FAR_OFF)
	_player(LATE, FAR_OFF)
	for peer: int in CREW:
		GameState.add_player(peer)
	_set_condition(LATE, PlayerCondition.Kind.DEAD)
	_end_first_chapter()
	assert_eq(standing.told, [] as Array[StringName], "nobody stands at the farm in Chapter 1")
	assert_true(StoryChapters.go_on())
	assert_eq(_brought.size(), 0, "the word goes out before anybody moves")
	director.advance(now + TICK)
	assert_eq(Story.state.flag(&"step.entered"), &"walk_out")
	assert_eq(Story.state.flag(&"man.three"), &"down")
	assert_eq(standing.told, [&"start"] as Array[StringName], "put there when somebody comes")
	for peer: int in CREW:
		assert_has(PLACES_ON.start, _brought.get(peer, Vector3.INF), "peer %d" % peer)
		assert_eq(Combat.player_health.get_health(peer), 100.0)
	assert_eq(Combat.player_health.get_condition(LATE), PlayerCondition.Kind.ALIVE)
	_brought.clear()
	_play_for(20.0)
	assert_eq(_brought.size(), 0, "once")
	assert_eq(said.slice(-1), [&"too_far"] as Array[StringName])
	assert_eq(steps.slice(-2), [&"end_card", &"walk_out"] as Array[StringName])


## What was said to Chapter 1 stays there, and nothing is connected twice.
func test_taking_over_twice_is_one_connection() -> void:
	_player(HOST, FAR_OFF)
	_end_first_chapter()
	StoryChapters.go_on()
	_play_for(1.0)
	for animals: StubStoryPacks in [packs, farm]:
		assert_eq(animals.gave_up.get_connections().size(), 1)
	assert_eq(_connections_to(EventBus.enemy_killed), 1)
	assert_eq(_connections_to(EventBus.player_died), 1)
	var before: int = Story.state.revision
	farm.gave_up.emit(7)
	assert_eq(Story.state.flag(&"fetcher.7"), StoryPacks.HOME)
	assert_eq(Story.state.revision, before + 1)


func test_the_fallen_of_the_last_chapter_are_no_falls_of_this_one() -> void:
	_player(HOST, FAR_OFF)
	_end_first_chapter()
	_set_condition(HOST, PlayerCondition.Kind.DOWNED)
	_tick()
	var fallen: int = Story.state.count(&"crew.fallen")
	StoryChapters.go_on()
	_play_for(1.0)
	assert_eq(Story.state.count(&"crew.fallen"), fallen)
	assert_false(standing.told.has(&"start_over"))


func test_a_fresh_scene_in_the_middle_finds_the_animals_whole() -> void:
	_player(HOST, PLACES_ON.at[&"man.ledge"])
	_put_into(&"house")
	_tick()
	assert_eq(standing.told, [&"start", &"start_over"] as Array[StringName])
	assert_eq(_brought.size(), 0, "whoever joins or carries on is put there by who spawns them")


func test_a_story_begun_at_the_second_chapter_only_waits_for_somebody_to_come() -> void:
	_player(HOST, PLACES_ON.start[0])
	Story.state = StoryChapters.prepared(&"ch2")
	_put_level()
	_play_for(1.0)
	assert_eq(standing.told, [&"start"] as Array[StringName])
	assert_eq(_brought.size(), 0)


func test_the_animals_are_whole_again_as_the_first_gets_up() -> void:
	_player(HOST, PLACES_ON.at[&"yard"])
	_player(FRIEND, PLACES_ON.at[&"yard"])
	_put_into(&"tile_yard")
	_play_for(1.0)
	standing.told.clear()
	_set_condition(HOST, PlayerCondition.Kind.DEAD)
	_tick()
	assert_eq(farm.times_sent_home, 0, "one is still up")
	_set_condition(FRIEND, PlayerCondition.Kind.DOWNED)
	_play_for(5.0)
	assert_eq(farm.times_sent_home, 1)
	assert_eq(standing.told, [] as Array[StringName], "not while they lie there")
	_set_condition(FRIEND, PlayerCondition.Kind.ALIVE)
	_play_for(5.0)
	assert_eq(standing.told, [&"start_over"] as Array[StringName], "once")


func test_the_wind_calls_the_farms_own_to_the_barn() -> void:
	_player(HOST, PLACES_ON.at[&"man.tag"])
	_put_into(&"note", {&"line.day_twelve": &"said"})
	_play_for(1.0)
	assert_eq(farm.calls.size(), 1)
	var call: Array = farm.calls[0]
	assert_eq(call[0], 0, "the farm's only den")
	assert_eq(call[1], PLACES_ON.at[&"barn"])
	assert_eq(Array(call[2] as PackedInt32Array), ALL_NUMBERS)
	assert_eq(call[3], 0.75)
	assert_eq(packs.calls.size(), 0, "the yard's are not asked")


## With the wind up and the crew gone on: they go home, and none stands there
## any more.
func test_the_end_card_sends_the_farms_home() -> void:
	_player(HOST, PLACES_ON.at[&"man.on"])
	_put_into(&"wind")
	assert_true(_play_to(&"end_card", 30.0))
	assert_eq(farm.times_sent_home, 1)
	assert_eq(standing.told.back(), &"stop")


## The scene is fresh, and so are they, at their spots: the roof is enough to
## bring them, and nobody who was beaten has to be called.
func test_carrying_on_in_the_wind_starts_them_over_and_calls_nobody() -> void:
	_player(HOST, PLACES_ON.at[&"man.tag"])
	_put_into(&"wind", {&"cue.wind": &"fired"})
	_play_for(1.0)
	assert_eq(standing.told, [&"start", &"start_over"] as Array[StringName])
	assert_eq(farm.calls.size(), 0)


## Quiet at the farm is what counts there, and nobody waits for the yard's.
func test_only_the_animals_of_the_chapter_are_listened_to() -> void:
	_player(HOST, PLACES_ON.at[&"yard"])
	_put_into(&"tile_yard")
	_tick()
	packs.call_pack(0, Vector3.ZERO, PackedInt32Array([1]))
	assert_eq(director._animals.waiting_count(), 0)
	farm.call_pack(0, Vector3.ZERO, PackedInt32Array([7]))
	assert_eq(director._animals.waiting_count(), 1)
	_tick()
	assert_false(director._animals.is_quiet())
	assert_eq(director._animals.quiet_for(), 0.0)


func _connections_to(heard: Signal) -> int:
	return heard.get_connections().filter(func(connection: Dictionary) -> bool:
		return (connection["callable"] as Callable).get_object() == director).size()
