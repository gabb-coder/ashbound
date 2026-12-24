extends StoryLevelCase
## What Chapter 2 has besides the farm (acre_parts.tscn): its places, the
## howl from far off, the marks that lead up to whoever wakes, and what a
## peer does for its own player as the chapter begins.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const ACRE: AcreFeel = preload("res://src/story/content/ch2/feel.tres")
const FRIEND: int = 5
const WAKES_AT: Vector3 = Vector3(-548.7, 18.802, -599.0)

## Loaded, not preloaded: see test_story_content.gd.
var _places: ChapterPlaces = load("res://src/story/content/ch2/places.tres")

var _parts: Node3D
var _seed_before: int


func before_each() -> void:
	super()
	_seed_before = GameState.ground_seed
	StoryGround.new().suit(GameState.WorldKind.STORY)
	add_child_autofree(ChunkManager.new())
	_begin_acre()
	_parts = _level.get_node("AcreParts")


func after_each() -> void:
	for peer: int in [ME, FRIEND]:
		GameState.clear_player_position(peer)
	super()
	GameState.ground_seed = _seed_before


func _begin_acre() -> void:
	Story.state = StoryChapters.prepared(&"ch2")
	Story.change(ChapterData.named("ch2").first_step().enter_changes)
	_enter_yard()


func _marks() -> Array[DragGroove]:
	return (_parts.get_node("WakeMarks") as WakeMarks).get_marks()


func _die_and_wake(peer: int, fell_at: Vector3, wakes_at: Vector3 = WAKES_AT) -> void:
	GameState.set_player_position(peer, fell_at)
	EventBus.player_died.emit(peer)
	EventBus.player_respawned.emit(peer, wakes_at)


func _own_player() -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.set_multiplayer_authority(ME)
	add_child_autofree(player)
	player.set_process(false)
	player.set_physics_process(false)
	return player


func _weapon_of(player: Player) -> Weapon:
	return player.get_node("Head/Camera3D/Weapon")


## Of the marks as they lie: the first and the last row's middle.
func _ends_of(mark: DragGroove) -> Array[Vector3]:
	var pieces: Array[MeshInstance3D] = mark.get_pieces()
	var first: AABB = pieces[0].get_aabb()
	var last: AABB = pieces[-1].get_aabb()
	return [first.get_center(), last.get_center()]


func test_every_place_is_there_once_and_where_the_data_has_it() -> void:
	for id: StringName in _places.at:
		var place: Node3D = _level.get_place(id)
		assert_not_null(place, id)
		assert_eq(place.global_position, _places.at[id], id)
		var found: Array = get_tree().get_nodes_in_group(&"story_place").filter(
			func(node: Node) -> bool: return node.get(&"place_id") == id)
		assert_eq(found.size(), 1, id)


func test_the_places_go_with_the_world_as_it_is_shifted() -> void:
	var before: Vector3 = _level.get_place(&"farm").global_position
	assert_true(WorldOrigin.update_origin(Vector3(-600.0, 0.0, -600.0)))
	await wait_process_frames(1)
	assert_eq(WorldOrigin.to_world(_level.get_place(&"farm").global_position), before)


func test_the_howl_comes_from_its_place_and_only_as_it_happens() -> void:
	var howl: CueSound = _parts.get_node("FarHowl")
	assert_almost_eq(howl.global_position.distance_to(_places.at[&"far_howl"]), 0.0, 0.01)
	Story.change({
		&"cue.far_howl.at": NetManager.session_time() - LONG_AGO, &"cue.far_howl": &"fired",
	})
	assert_does_not_have(_heard, &"howl_far", "told of it late")
	Story.change({&"cue.far_howl": &"ready"})
	Story.change({
		&"cue.far_howl.at": NetManager.session_time(), &"cue.far_howl": &"fired",
	})
	assert_has(_heard, &"howl_far")


## The long way from the fifth man to the ledge begins with another, nearer.
func test_a_nearer_howl_comes_at_the_fifth_man_and_only_as_it_happens() -> void:
	var howl: CueSound = _parts.get_node("NearerHowl")
	var five: Vector3 = _places.at[&"man.five"]
	var here: Vector3 = howl.global_position
	assert_lt(here.distance_to(five), _places.at[&"far_howl"].distance_to(five) - 100.0)
	assert_gt(here.distance_to(five), 150.0, "and still far off")
	assert_almost_eq(here.y, ChunkManager.active.ground_height(here), 0.1)
	Story.change({
		&"cue.at_five.at": NetManager.session_time() - LONG_AGO, &"cue.at_five": &"fired",
	})
	assert_does_not_have(_heard, &"howl_far", "told of it late")
	Story.change({&"cue.at_five": &"ready"})
	Story.change({&"cue.at_five.at": NetManager.session_time(), &"cue.at_five": &"fired"})
	assert_eq(_heard.count(&"howl_far"), 1)
	Story.change({&"step": &"house"})
	assert_eq(_heard.count(&"howl_far"), 1, "once")


func test_marks_lead_up_to_whoever_wakes_from_where_they_fell() -> void:
	_die_and_wake(FRIEND, _places.at[&"yard"])
	assert_eq(_marks().size(), 1)
	var ends: Array[Vector3] = _ends_of(_marks()[0])
	var yard: Vector3 = _places.at[&"yard"]
	assert_lt(ends[0].distance_to(yard), ends[1].distance_to(yard), "it begins on that side")
	assert_lt(ends[1].distance_to(WAKES_AT), 4.0)
	assert_between(ends[0].distance_to(WAKES_AT), 4.0, ACRE.mark_length)
	for mark: MeshInstance3D in _marks()[0].get_pieces():
		var lies: Vector3 = mark.get_aabb().get_center()
		assert_almost_eq(lies.y, ChunkManager.active.ground_height(lies), 0.6)


func test_no_marks_for_who_was_brought_or_fell_where_they_wake() -> void:
	GameState.set_player_position(FRIEND, _places.at[&"yard"])
	EventBus.player_respawned.emit(FRIEND, WAKES_AT)
	assert_eq(_marks().size(), 0, "nobody died")
	_die_and_wake(FRIEND, WAKES_AT + Vector3(1.0, 0.0, 0.0))
	assert_eq(_marks().size(), 0, "hardly moved")
	Story.change({&"chapter": &"ch1"})
	_die_and_wake(FRIEND, _places.at[&"yard"])
	assert_eq(_marks().size(), 0, "the yard's story has none")
	Story.change({&"chapter": &"ch2"})
	GameState.set_player_position(FRIEND, _places.at[&"yard"])
	EventBus.player_died.emit(FRIEND)
	Story.change({&"chapter": &"ch1"})
	EventBus.player_respawned.emit(FRIEND, WAKES_AT)
	assert_eq(_marks().size(), 0, "brought to another chapter's start")


func test_only_the_last_few_marks_are_kept() -> void:
	for fall: int in ACRE.marks_kept + 2:
		_die_and_wake(FRIEND, _places.at[&"yard"])
	assert_eq(_marks().size(), ACRE.marks_kept)
	await wait_process_frames(2)
	assert_eq(_parts.get_node("WakeMarks").get_child_count(), ACRE.marks_kept)


## Straight, unless a Standing Man or the box is in the way.
func test_a_mark_goes_past_what_stands_there() -> void:
	var here: Vector3 = Vector3.ZERO
	var fell: Vector3 = Vector3(0.0, 0.0, -50.0)
	assert_eq(WakeMarks.way_from(fell, here, [], ACRE), Vector2(0.0, -1.0))
	var man: Array[Vector3] = [Vector3(0.0, 0.0, -4.0)]
	var way: Vector2 = WakeMarks.way_from(fell, here, man, ACRE)
	var turned: float = absf(way.angle_to(Vector2(0.0, -1.0)))
	assert_almost_eq(rad_to_deg(turned), ACRE.mark_turn, 0.01, "the least turn that clears him")
	for wake: StoryWakePlace in _places.wakes:
		for spot: Vector3 in wake.spots:
			for from: StringName in [&"yard", &"man.tag", &"man.four", &"hooks"]:
				var chosen: Vector2 = WakeMarks.way_from(
					_places.at[from], spot, _places.at.values() as Array[Vector3], ACRE)
				assert_true(
					chosen == Vector2.ZERO or WakeMarks._is_clear(
						spot, chosen, _places.at.values() as Array[Vector3], ACRE),
					"%s from %s" % [spot, from])


func test_who_wakes_looks_along_their_marks() -> void:
	var player: Player = _own_player()
	_die_and_wake(ME, WAKES_AT + Vector3(0.0, 0.0, 60.0))
	var way: Vector2 = WakeMarks.way_from(
		WAKES_AT + Vector3(0.0, 0.0, 60.0), WAKES_AT, _places.at.values() as Array[Vector3], ACRE)
	var look: Vector3 = -player.global_basis.z
	assert_almost_eq(Vector2(look.x, look.z).angle_to(way), 0.0, 0.01)


## The host goes on: every peer fills its own weapon, once, and looks the way
## the chapter goes as it is put there.
func test_going_on_fills_the_weapon_and_turns_the_player() -> void:
	Story.state = StoryState.new_story(&"ch1")
	Story.change({&"step": &"end_card"})
	_enter_yard()
	var player: Player = _own_player()
	var full: Vector2i = Vector2i(_weapon_of(player).ammo_in_magazine, _weapon_of(player).ammo_in_reserve)
	_weapon_of(player).ammo_in_reserve = 3
	player.apply_look(Vector2(2.0, 0.4))
	EventBus.player_respawned.emit(ME, Vector3.ZERO)
	assert_eq(_weapon_of(player).ammo_in_reserve, 3, "nothing for waking in the yard")
	var turned: float = player.get_yaw()
	assert_true(StoryChapters.go_on())
	assert_eq(_weapon_of(player).ammo_in_reserve, full.y)
	assert_eq(_weapon_of(player).ammo_in_magazine, full.x)
	assert_eq(player.get_yaw(), turned, "not before they are there")
	EventBus.player_respawned.emit(ME, _places.start[0])
	assert_almost_eq(player.get_yaw(), _places.start_facing, 0.001)
	assert_almost_eq(player.get_pitch(), 0.0, 0.001)
	_weapon_of(player).ammo_in_reserve = 3
	Story.change({&"step": &"fallen_man"})
	assert_eq(_weapon_of(player).ammo_in_reserve, 3, "nor for a step")
