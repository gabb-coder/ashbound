extends DragTryCase
## The drag try-out as a whole: only a preview offers it, its sounds are
## sound, and its scene starts on its card and is played by its rules.

const SOUNDS: HaulSounds = preload("res://src/tryout/default_haul_sounds.tres")


func _choose(choice: DragTryCard.Choice) -> Node:
	(get_tree().current_scene as DragTry).card.chosen.emit(choice)
	await wait_process_frames(3)
	return get_tree().current_scene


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
	open()
	assert_eq(drag_try.card.card, DragTryCard.Card.START)
	assert_true(GameState.menu_open)
	await wait_physics_frames(10)
	assert_eq(drag_try.hauler.phase, Hauler.Phase.WATCHING)
	assert_eq(drag_try.hauler.phase_seconds, 0.0)
	drag_try.card.chosen.emit(DragTryCard.Choice.START)
	assert_eq(drag_try.card.card, DragTryCard.Card.NONE)
	assert_false(GameState.menu_open)
	assert_true(drag_try.hauler.is_awake)


func test_standing_still_gets_you_taken_unhurt_and_a_jump_gets_you_loose() -> void:
	open(hurried())
	drag_try.card.chosen.emit(DragTryCard.Choice.START)
	var health: float = Combat.player_health.get_health(1)
	await wait_for(Hauler.Phase.HAULING, 8.0)
	await wait_until(func() -> bool: return drag_try.rider.mode == HauledPlayer.Mode.HELD, 3.0)
	await wait_seconds(1.0)
	assert_eq(drag_try.rider.mode, HauledPlayer.Mode.HELD)
	assert_lt(drag_try.player.global_position.z, drag_try.start_at.z - 0.5, "hauled toward the lamp")
	assert_eq(Combat.player_health.get_health(1), health)
	var jaws_off: Vector3 = drag_try.monster.global_position - drag_try.player.global_position
	assert_lt(Vector2(jaws_off.x, jaws_off.z).length(), 1.6, "it is still at your shoulder")
	Input.action_press(&"jump")
	await wait_physics_frames(3)
	Input.action_release(&"jump")
	assert_eq(drag_try.hauler.phase, Hauler.Phase.CIRCLING)
	assert_true(drag_try.hauler.is_wary())
	await wait_until(func() -> bool: return drag_try.rider.is_free(), 3.0)
	assert_true(drag_try.rider.is_free(), "on your feet again")
	assert_true(drag_try.player.is_physics_processing(), "and your own master")


func test_running_puts_it_off_and_it_tries_again() -> void:
	var tuning: HaulSettings = hurried()
	tuning.held_until = 1.0
	tuning.wary_seconds = 0.6
	open(tuning)
	drag_try.card.chosen.emit(DragTryCard.Choice.START)
	await wait_for(Hauler.Phase.BREATHING, 8.0)
	Input.action_press(&"sprint")
	Input.action_press(&"move_forward")
	await wait_for(Hauler.Phase.CIRCLING, 2.0)
	assert_true(drag_try.rider.is_free())
	await wait_until(func() -> bool: return drag_try.hauler.is_wary(), 1.0)
	assert_true(drag_try.hauler.is_wary())
	Input.action_release(&"sprint")
	Input.action_release(&"move_forward")
	await wait_for(Hauler.Phase.BREATHING, 10.0)


func test_running_as_it_springs_leaves_it_with_nothing() -> void:
	var tuning: HaulSettings = hurried()
	tuning.grip_at = 1.0
	open(tuning)
	drag_try.card.chosen.emit(DragTryCard.Choice.START)
	await wait_for(Hauler.Phase.HAULING, 8.0)
	Input.action_press(&"sprint")
	Input.action_press(&"move_forward")
	await wait_for(Hauler.Phase.CIRCLING, 0.9)
	assert_true(drag_try.rider.is_free())


func test_the_view_is_yours_while_it_hauls() -> void:
	open(hurried())
	drag_try.card.chosen.emit(DragTryCard.Choice.START)
	await wait_for(Hauler.Phase.HAULING, 8.0)
	await wait_until(func() -> bool: return drag_try.rider.mode == HauledPlayer.Mode.HELD, 3.0)
	var before: float = drag_try.player.global_rotation.y
	drag_try.player.apply_look(Vector2(0.5, 0.0))
	assert_almost_eq(
		angle_difference(before, drag_try.player.global_rotation.y), -0.5, 0.001, "at once, and whole"
	)
	drag_try.player.apply_look(Vector2(-3.0, 0.0))
	await wait_physics_frames(2)
	var aside: float = angle_difference(drag_try.rider.drawn()[3], drag_try.player.global_rotation.y)
	assert_almost_eq(aside, deg_to_rad(HAUL.most_look_aside), 0.02, "no further than a neck goes")


func test_shot_after_it_brought_you_in_it_leaves_for_good() -> void:
	open(hurried())
	drag_try.settings.shot_card_after = 0.5
	drag_try.card.chosen.emit(DragTryCard.Choice.START)
	await wait_for(Hauler.Phase.HAULING, 8.0)
	await wait_for(Hauler.Phase.SEATED, 25.0)
	await wait_until(func() -> bool: return drag_try.hauler.seated_for() > 0.1, 8.0)
	drag_try.rider.rise()
	var figure: MonsterFigure = drag_try.monster.get_node(^"Figure") as MonsterFigure
	assert_eq((figure.expression as HaulExpression).doing, HaulExpression.Doing.SITTING)
	drag_try.monster.damageable.take_hit(10.0, &"body", Vector3.FORWARD, 170.0)
	assert_eq(drag_try.hauler.phase, Hauler.Phase.LEAVING)
	assert_eq((figure.expression as HaulExpression).doing, HaulExpression.Doing.HUNTING)
	await wait_until(func() -> bool: return drag_try.card.card != DragTryCard.Card.NONE, 4.0)
	assert_eq(drag_try.card.card, DragTryCard.Card.SHOT_AFTER)


func test_whoever_runs_far_out_is_told_and_then_let_go() -> void:
	open()
	drag_try.card.chosen.emit(DragTryCard.Choice.START)
	drag_try.player.place(Vector3(0.0, 0.0, HAUL.far_out + 2.0))
	await wait_physics_frames(3)
	assert_eq(drag_try._help(), DragTry.HINT_FAR)
	assert_eq(drag_try.card.card, DragTryCard.Card.NONE)
	drag_try.player.place(Vector3(0.0, 0.0, HAUL.too_far_out + 2.0))
	await wait_physics_frames(3)
	assert_eq(drag_try.card.card, DragTryCard.Card.TOO_FAR)
	assert_eq(drag_try.hauler.phase, Hauler.Phase.LEAVING, "nobody is taken behind the card")
	assert_lt(HAUL.too_far_out, WorldOrigin.shift_threshold * 0.5, "the ground stays under them")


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
