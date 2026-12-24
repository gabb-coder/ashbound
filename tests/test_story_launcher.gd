extends GutTest
## Starting the story, and going back to free roam, with the real main scene
## as a child of the test: a fresh one in the old one's place, with nothing
## of what went before left in it.

const MAIN_SCENE: PackedScene = preload("res://src/main.tscn")
const TEST_PORT: int = 47823
const HOST: int = NetManager.HOST_PEER_ID
const GUEST: int = 5
## Past WorldOrigin.shift_threshold, on the open ground, m.
const FAR_OUT: Vector3 = Vector3(600.0, 0.0, 0.0)
const SEED: int = 77
const HURT_TO: float = 20.0
## Long enough for the ground to be baked and the packs to spawn, s.
const PACK_SECONDS: float = 8.0
## The ground's setting for its hot patches, which a story puts out.
const HOT_SPOTS: StringName = &"hot_spots"

var _holder: Node
var _loads: int = 0


func before_each() -> void:
	WorldOrigin.reset()
	GameState.ground_seed = SEED
	_loads = 0
	_holder = Node.new()
	_holder.name = "Holder"
	add_child_autofree(_holder)
	for child: String in ["Before", "Main", "After"]:
		var node: Node = MAIN_SCENE.instantiate() if child == "Main" else Node.new()
		node.name = child
		_holder.add_child(node)
	EventBus.story_loaded.connect(_note_load)
	await wait_physics_frames(3)


func after_each() -> void:
	EventBus.story_loaded.disconnect(_note_load)
	NetManager.leave_game()
	GameState.reset()
	GameState.world_kind = GameState.WorldKind.FREE
	Story.state = StoryState.new()
	Story._messages.live.forget()
	Story._messages.lines.forget()
	Story.host_left_card = false
	Story.menu_starts_closed = false
	Combat.player_health.reset()
	Combat.forget_peer(HOST)
	WorldOrigin.reset()


func test_a_fresh_scene_takes_the_old_ones_place() -> void:
	var before: Node = _main()
	assert_true(Story.start_story())
	assert_false(Story.start_story(), "one at a time")
	assert_true(is_instance_valid(before), "not before this frame is over")
	await wait_physics_frames(3)
	assert_false(is_instance_valid(before))
	assert_eq(_holder.get_children().map(func(child: Node) -> String: return child.name), [
		"Before", "Main", "After",
	])
	assert_eq(_loads, 1)
	assert_true(Story.is_active())
	assert_not_null(ChunkManager.active.generator.layout, "on the story's own ground")
	assert_eq(Story.state.flag(&"step"), &"walk_in")
	assert_false((_main().get_node("LobbyMenu") as LobbyMenu).is_open())
	assert_not_null(_loader().get_level())
	assert_eq(_loader().get_level().get_path(), NodePath(str(_main().get_path())
		+ "/Sandbox/StoryLevelLoader/StoryLevel"))


func test_a_player_far_out_and_hurt_starts_in_the_story_whole() -> void:
	await _go_far_out()
	assert_ne(WorldOrigin.offset, Vector3i.ZERO)
	Combat.player_health.damage(
		HOST, Combat.player_health.get_health(HOST) - HURT_TO, FAR_OUT, &"test"
	)
	assert_eq(Combat.player_health.get_health(HOST), HURT_TO)
	Combat.rounds.launch(Shot.create(
		WorldOrigin.to_world(_player().get_eye_position()), Vector3.UP, NetManager.session_time(),
		_player().get_weapon_data(), HOST
	))
	assert_eq(Combat.rounds.get_round_count(), 1)
	assert_true(Story.start_story())
	await wait_physics_frames(5)
	assert_eq(WorldOrigin.offset, Vector3i.ZERO)
	assert_eq(Combat.rounds.get_round_count(), 0)
	assert_eq(Combat.player_health.get_health(HOST), Combat.player_health.settings.max_health)
	assert_almost_eq(_player().get_world_position(), Vector3(-10.0, 0.0, 100.0), Vector3.ONE * 0.1)
	assert_almost_eq(-_player().global_basis.z, Vector3.FORWARD, Vector3.ONE * 0.01, "to the arch")
	assert_eq(_main().get_node("Sandbox").global_position, Vector3.ZERO, "the yard is in its place")
	assert_true(_player().is_grounded())
	var panel: HudHealthPanel = _main().get_node("HUD").get_node("%Vitals/HealthPanel")
	assert_eq(panel.get_number_text(), "100")


## In the game Main is the current scene, unlike in the rest of these tests.
func test_the_fresh_scene_is_the_current_one_if_the_old_one_was() -> void:
	_main().free()
	var tree: SceneTree = get_tree()
	var current_before: Node = tree.current_scene
	var old: Node = MAIN_SCENE.instantiate()
	tree.root.add_child(old)
	tree.current_scene = old
	assert_true(Story.start_story())
	await wait_physics_frames(3)
	var main: Node = tree.get_first_node_in_group(StoryLauncher.MAIN_GROUP)
	assert_false(is_instance_valid(old))
	assert_eq(main.get_parent(), tree.root)
	assert_eq(tree.current_scene, main)
	tree.current_scene = current_before
	main.free()


## Where someone stood in the old scene is no place in the new one.
func test_nobodys_old_place_is_kept() -> void:
	GameState.set_player_position(GUEST, FAR_OUT)
	Story.start_story()
	await wait_physics_frames(3)
	assert_eq(_loads, 1)
	assert_false(GameState.has_player_position(GUEST))


func test_a_downed_player_starts_standing() -> void:
	Combat.player_health.damage(HOST, 1000.0, Vector3.ZERO, &"test")
	assert_eq(Combat.player_health.get_condition(HOST), PlayerCondition.Kind.DOWNED)
	Story.start_story()
	await wait_physics_frames(5)
	assert_eq(Combat.player_health.get_condition(HOST), PlayerCondition.Kind.ALIVE)
	assert_eq(_player().get_movement_state().stance, PlayerStance.Kind.STAND)


func test_free_roam_after_a_story_is_as_it_was_before() -> void:
	var ground: Dictionary = _ground_look()
	var enemies: int = await _await_packs()
	assert_gt(enemies, 0)
	await _go_far_out()
	Story.start_story()
	await wait_physics_frames(3)
	Story.change({&"vent.two": StoryState.LID_LIDDED, &"step": &"lid_five"})
	Story.set_carry(&"lid_one", HOST, Vector3.ZERO, 0.0)
	Story.play_line(&"line", 0.0)
	assert_true(Story.start_free_roam())
	await wait_physics_frames(3)
	assert_eq(_loads, 2)
	assert_false(Story.is_active())
	assert_eq(ChunkManager.active.generator.ground_seed, SEED)
	assert_null(ChunkManager.active.generator.layout)
	assert_null(_loader().get_level())
	assert_eq(Story.state.values.size(), 0)
	assert_null(Story.get_carry(&"lid_one"))
	assert_eq(Story.lines_played.size(), 0)
	assert_eq(WorldOrigin.offset, Vector3i.ZERO)
	assert_almost_eq(_player().get_world_position(), Vector3.ZERO, Vector3.ONE * 0.1)
	assert_eq(_ground_look(), ground)
	assert_eq(await _await_packs(), enemies)


func test_a_story_goes_on_from_a_saved_state_without_its_moments() -> void:
	var saved: StoryState = StoryState.new_story(&"ch1")
	saved.apply({&"step": &"lid_five", &"stone.at": 4.0, &"vent.two": StoryState.LID_LIDDED})
	Story._messages.lines.catch_up(["another_storys"])
	assert_true(Story.continue_from(saved))
	saved.apply({&"step": &"peg"})
	await wait_physics_frames(3)
	assert_eq(Story.state.flag(&"step"), &"lid_five")
	assert_eq(Story.lines_played.size(), 0)
	assert_null(Story.state.get_value(&"stone.at"))
	assert_eq(Story.state.flag(&"vent.two"), StoryState.LID_LIDDED)
	assert_almost_eq(
		_player().get_world_position(), Vector3.ZERO, Vector3.ONE * 0.1, "past the walk in"
	)


func test_nothing_starts_online() -> void:
	var before: Node = _main()
	NetManager.host_game(TEST_PORT)
	assert_false(Story.start_story())
	await wait_process_frames(2)
	assert_eq(_main(), before)
	assert_false(Story.is_active())


## A session begun in the same frame keeps the scene it began in.
func test_a_session_begun_meanwhile_keeps_its_scene() -> void:
	var before: Node = _main()
	assert_true(Story.start_story())
	NetManager.host_game(TEST_PORT)
	await wait_process_frames(2)
	assert_eq(_main(), before)
	assert_false(Story.is_active())
	NetManager.leave_game()
	assert_true(Story.start_story(), "and it can be tried again")
	await wait_process_frames(2)


## This peer has been a guest in a story, and its host goes.
func test_a_guest_goes_on_alone_when_the_host_leaves() -> void:
	var theirs: StoryState = StoryState.new_story(&"ch1")
	theirs.apply({
		&"step": &"lid_five", &"stone.at": 80.0, &"vent.two": StoryState.LID_LIDDED,
		&"vent.five": StoryState.LID_SET, &"vent.five.packed": 0.5,
	})
	_join_a_story(theirs, ["one", "two"])
	Story._messages._take_line(&"two", 80.0)
	Story._messages.live.take_carry(&"lid_three", HOST, Vector3.ZERO, 0.0)
	Story._messages.live.take_hold(&"vent.five", [HOST], 70.0, 90.0, false)
	assert_not_null(_loader().get_level(), "the story's things came with the host's word")
	NetManager.end_session(NetManager.END_HOST_DISCONNECTED)
	await wait_physics_frames(3)
	assert_eq(_loads, 1)
	assert_true(Story.is_active() and Story.is_host())
	assert_false((_main().get_node("LobbyMenu") as LobbyMenu).is_open())
	var story_hud: StoryHud = _main().get_node("HUD/Root/StoryHud")
	assert_true(story_hud.get_parts().host_left_card.visible)
	assert_eq(Story.state.flag(&"step"), &"lid_five")
	assert_null(Story.state.get_value(&"stone.at"))
	assert_eq(Story.state.flag(&"vent.two"), StoryState.LID_LIDDED)
	assert_eq(Story.state.flag(&"vent.five"), StoryState.LID_OPEN)
	assert_eq(Story.state.get_value(&"vent.five.packed"), 0.5)
	assert_null(Story.get_carry(&"lid_three"))
	assert_null(Story.get_hold(&"vent.five"))
	assert_eq(Story.lines_played, [&"one", &"two"] as Array[StringName], "it still heard them")
	assert_eq(Story._messages.lines.last_id, &"", "told by the host's clock, which is gone")
	Story.change({&"step": &"lid_six"})
	assert_eq(Story.state.flag(&"step"), &"lid_six", "it decides now")


func test_a_guest_that_leaves_goes_on_alone_with_the_menu_as_it_was() -> void:
	_join_a_story(StoryState.new_story(&"ch1"))
	NetManager.leave_game()
	await wait_physics_frames(3)
	assert_eq(_loads, 1)
	assert_true(Story.is_active())
	assert_false(Story.host_left_card or Story.menu_starts_closed)


func test_the_storys_things_come_and_go_live_on_a_guest() -> void:
	assert_null(_loader().get_level())
	_join_a_story(StoryState.new_story(&"ch1"))
	var level: Node = _loader().get_level()
	assert_not_null(level)
	GameState.world_kind = GameState.WorldKind.FREE
	assert_null(_loader().get_level())
	await wait_process_frames(2)
	assert_false(is_instance_valid(level))
	NetManager.leave_game()


## What this peer had moved in a story of its own is not where the host has
## it.
func test_a_guest_from_its_own_story_finds_the_hosts_things_afresh() -> void:
	Story.start_story()
	await wait_physics_frames(3)
	var own_level: Node = _loader().get_level()
	_join_a_story(StoryState.new_story(&"ch1"))
	var level: Node = _loader().get_level()
	assert_not_null(level)
	assert_ne(level, own_level)
	assert_eq(level.name, StoryLevelLoader.LEVEL_NAME, "at the same path as the host's")
	await wait_process_frames(2)
	assert_false(is_instance_valid(own_level))
	NetManager.leave_game()
	await wait_physics_frames(3)


func _main() -> Node:
	return _holder.get_node("Main")


func _loader() -> StoryLevelLoader:
	return _main().get_node("Sandbox/StoryLevelLoader")


func _player() -> Player:
	return (_main().get_node("Players") as PlayerSpawner).get_local_player()


func _go_far_out() -> void:
	var height: float = ChunkManager.active.ground_height(FAR_OUT)
	_player().place(FAR_OUT + Vector3.UP * height)
	await wait_physics_frames(3)


## What a story does to the yard's ground and lights, as they are now.
func _ground_look() -> Dictionary:
	var sandbox: Node = _main().get_node("Sandbox")
	var material: ShaderMaterial = (sandbox.get_node("Ground") as CSGBox3D).material
	var look: Dictionary = {
		HOT_SPOTS: material.get_shader_parameter(HOT_SPOTS), "yard": sandbox.global_transform,
	}
	for light: Node in sandbox.find_children("*", "OmniLight3D", true, false):
		look[sandbox.get_path_to(light)] = (light as OmniLight3D).light_energy
	return look


## How many monsters there are once the packs have come.
func _await_packs() -> int:
	var packs_there: Callable = func() -> bool: return not Combat.enemies.get_monsters().is_empty()
	await wait_until(packs_there, PACK_SECONDS)
	return Combat.enemies.get_monsters().size()


## As in test_story.gd: a join as far as this peer can tell.
func _join_a_story(theirs: StoryState, said: PackedStringArray = []) -> void:
	assert_eq(NetManager.join_game("127.0.0.1", TEST_PORT), OK)
	EventBus.session_started.emit()
	NetManager._take_world_seed(GameState.ground_seed, GameState.WorldKind.STORY)
	var snapshot: Dictionary = theirs.to_dictionary()
	snapshot["lines"] = said
	Story._messages._take_catch_up(snapshot, StoryState.CONTENT_VERSION)


func _note_load() -> void:
	_loads += 1
