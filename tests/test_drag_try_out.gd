extends GutTest
## The drag try-out as a whole: only a preview offers it, its sounds are
## sound, and its scene starts on its card and is played by its rules.

const SCENE: PackedScene = preload("res://src/tryout/drag_try.tscn")
const SOUNDS: HaulSounds = preload("res://src/tryout/default_haul_sounds.tres")
const HAUL: HaulSettings = preload("res://src/tryout/default_haul.tres")

var _try: DragTry


func after_each() -> void:
	for action: StringName in [&"sprint", &"move_forward", &"jump", &"fire"]:
		Input.action_release(action)
	if is_instance_valid(_try):
		_try.free()
	GameState.menu_open = false
	TryOut.forget()


func _open(tuning: HaulSettings = null) -> void:
	_try = SCENE.instantiate()
	if tuning != null:
		_try.settings = tuning
	add_child(_try)


## So quick that a test can wait for it.
func _hurried() -> HaulSettings:
	var tuning: HaulSettings = HAUL.duplicate()
	tuning.first_seen = 9.0
	tuning.watch_seconds = 0.05
	tuning.after_howl_seconds = 0.05
	tuning.circle_at_least = 0.05
	tuning.stare_after = 0.05
	tuning.stare_seconds = 0.05
	tuning.still_seconds = 0.2
	tuning.close_speed = 6.0
	tuning.last_speed = 4.0
	tuning.breath_seconds = 0.1
	tuning.held_until = 0.2
	return tuning


func _choose(choice: DragTryCard.Choice) -> Node:
	(get_tree().current_scene as DragTry).card.chosen.emit(choice)
	await wait_process_frames(3)
	return get_tree().current_scene


func _wait_for(phase: Hauler.Phase, seconds: float) -> void:
	await wait_until(func() -> bool: return _try.hauler.phase == phase, seconds)
	assert_eq(
		Hauler.Phase.find_key(_try.hauler.phase), Hauler.Phase.find_key(phase)
	)


func test_this_build_does_not_offer_it() -> void:
	var menu: VBoxContainer = VBoxContainer.new()
	add_child_autofree(menu)
	assert_false(OS.has_feature(TryOut.PREVIEW_FEATURE))
	assert_false(TryOut.is_offered())
	assert_null(TryOut.offer_in(menu, Callable()))
	assert_eq(menu.get_child_count(), 0)


func test_the_button_goes_at_the_end_of_the_menu() -> void:
	var menu: VBoxContainer = VBoxContainer.new()
	add_child_autofree(menu)
	menu.add_child(Button.new())
	var asked: Array[Button] = []
	var button: Button = TryOut.add_button(
		menu, func(pressed: Button) -> bool:
			asked.append(pressed)
			return false
	)
	assert_eq(menu.get_child(1), button)
	assert_eq(button.text, TryOut.BUTTON_TEXT)
	var before: Node = get_tree().current_scene
	button.pressed.emit()
	await wait_process_frames(3)
	assert_eq(asked, [button] as Array[Button])
	assert_eq(get_tree().current_scene, before, "told that it may not")


func test_its_sounds_are_whole() -> void:
	for property: Dictionary in SOUNDS.get_property_list():
		if not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE or property.type != TYPE_OBJECT:
			continue
		var made: SoundSet = SOUNDS.get(property.name) as SoundSet
		assert_not_null(made, property.name)
		if made != null:
			assert_eq(made.get_problems(), PackedStringArray(), property.name)


func test_it_starts_on_its_card_with_nothing_moving() -> void:
	_open()
	assert_eq(_try.card.card, DragTryCard.Card.START)
	assert_true(GameState.menu_open)
	await wait_physics_frames(10)
	assert_eq(_try.hauler.phase, Hauler.Phase.WATCHING)
	assert_eq(_try.hauler.phase_seconds, 0.0)
	_try.card.chosen.emit(DragTryCard.Choice.START)
	assert_eq(_try.card.card, DragTryCard.Card.NONE)
	assert_false(GameState.menu_open)
	assert_true(_try.hauler.is_awake)


func test_standing_still_gets_you_taken_unhurt_and_a_jump_gets_you_loose() -> void:
	_open(_hurried())
	_try.card.chosen.emit(DragTryCard.Choice.START)
	var health: float = Combat.player_health.get_health(1)
	await _wait_for(Hauler.Phase.HAULING, 8.0)
	await wait_until(func() -> bool: return _try.rider.mode == HauledPlayer.Mode.HELD, 3.0)
	await wait_seconds(1.0)
	assert_eq(_try.rider.mode, HauledPlayer.Mode.HELD)
	assert_lt(_try.player.global_position.z, _try.start_at.z - 0.5, "hauled toward the lamp")
	assert_eq(Combat.player_health.get_health(1), health)
	var jaws_off: Vector3 = _try.monster.global_position - _try.player.global_position
	assert_lt(Vector2(jaws_off.x, jaws_off.z).length(), 1.6, "it is still at your shoulder")
	Input.action_press(&"jump")
	await wait_physics_frames(3)
	Input.action_release(&"jump")
	assert_eq(_try.hauler.phase, Hauler.Phase.CIRCLING)
	assert_true(_try.hauler.is_wary())
	await wait_until(func() -> bool: return _try.rider.is_free(), 3.0)
	assert_true(_try.rider.is_free(), "on your feet again")
	assert_true(_try.player.is_physics_processing(), "and your own master")


func test_running_puts_it_off_and_it_tries_again() -> void:
	var tuning: HaulSettings = _hurried()
	tuning.held_until = 1.0
	tuning.wary_seconds = 0.6
	_open(tuning)
	_try.card.chosen.emit(DragTryCard.Choice.START)
	await _wait_for(Hauler.Phase.BREATHING, 8.0)
	Input.action_press(&"sprint")
	Input.action_press(&"move_forward")
	await _wait_for(Hauler.Phase.CIRCLING, 2.0)
	assert_true(_try.rider.is_free())
	await wait_until(func() -> bool: return _try.hauler.is_wary(), 1.0)
	assert_true(_try.hauler.is_wary())
	Input.action_release(&"sprint")
	Input.action_release(&"move_forward")
	await _wait_for(Hauler.Phase.BREATHING, 10.0)


func test_running_as_it_springs_leaves_it_with_nothing() -> void:
	var tuning: HaulSettings = _hurried()
	tuning.grip_at = 1.0
	_open(tuning)
	_try.card.chosen.emit(DragTryCard.Choice.START)
	await _wait_for(Hauler.Phase.HAULING, 8.0)
	Input.action_press(&"sprint")
	Input.action_press(&"move_forward")
	await _wait_for(Hauler.Phase.CIRCLING, 0.9)
	assert_true(_try.rider.is_free())


func test_the_view_is_yours_while_it_hauls() -> void:
	_open(_hurried())
	_try.card.chosen.emit(DragTryCard.Choice.START)
	await _wait_for(Hauler.Phase.HAULING, 8.0)
	await wait_until(func() -> bool: return _try.rider.mode == HauledPlayer.Mode.HELD, 3.0)
	var before: float = _try.player.global_rotation.y
	_try.player.apply_look(Vector2(0.5, 0.0))
	assert_almost_eq(
		angle_difference(before, _try.player.global_rotation.y), -0.5, 0.001, "at once, and whole"
	)
	_try.player.apply_look(Vector2(-3.0, 0.0))
	await wait_physics_frames(2)
	var aside: float = angle_difference(_try.rider.drawn()[3], _try.player.global_rotation.y)
	assert_almost_eq(aside, deg_to_rad(HAUL.most_look_aside), 0.02, "no further than a neck goes")


func test_in_again_and_back_to_the_menu() -> void:
	var before: Node = get_tree().current_scene
	assert_true(TryOut.enter(get_tree()))
	await wait_process_frames(3)
	var first: DragTry = get_tree().current_scene as DragTry
	assert_not_null(first)
	var second: DragTry = await _choose(DragTryCard.Choice.AGAIN) as DragTry
	assert_not_null(second)
	assert_false(is_instance_valid(first), "the old one is gone")
	assert_eq(second.card.card, DragTryCard.Card.START)
	var main: Node = await _choose(DragTryCard.Choice.LEAVE)
	assert_true(main.is_in_group(StoryLauncher.MAIN_GROUP))
	assert_false(is_instance_valid(second))
	assert_true((main.get_node(^"LobbyMenu") as LobbyMenu).is_open())
	assert_true(GameState.menu_open)
	get_tree().current_scene = before
	main.free()


func test_nothing_of_a_story_goes_in_or_is_there_after() -> void:
	var before: Node = get_tree().current_scene
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")
	Story.set_carry(&"lid.a", 1, Vector3.ZERO, 0.0)
	assert_true(TryOut.enter(get_tree()))
	await wait_process_frames(3)
	assert_false(Story.is_active())
	assert_eq(Story.carried_by(1), &"")
	assert_true(Story.state.values.is_empty())
	var main: Node = await _choose(DragTryCard.Choice.LEAVE)
	assert_false(Story.is_active(), "free roam, as its menu says")
	get_tree().current_scene = before
	main.free()


func test_a_session_is_not_left_for_it() -> void:
	NetManager.host_game(0)
	if not NetManager.is_online():
		pending("no socket to host on here")
		return
	assert_false(TryOut.enter(get_tree()))
	NetManager.leave_game()
