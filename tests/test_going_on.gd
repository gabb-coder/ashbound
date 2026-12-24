extends StoryScreenCase
## From one chapter to the next on the screen: who is asked, what takes the
## crew on, and the black the next one opens on.

const MENU_SCENE: PackedScene = preload("res://src/ui/lobby_menu.tscn")

var _menu: LobbyMenu


func after_each() -> void:
	if is_instance_valid(_menu):
		_menu.free()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	NetManager.leave_game()
	super()


func _card() -> EndCard:
	return parts.end_card


func _opening() -> OpeningCard:
	return parts.opening_card


## At the end of `chapter`, with everything on the card there.
func _end(chapter: StringName = &"ch1") -> void:
	Story.state = StoryChapters.prepared(chapter)
	Story.state.apply({StoryState.STEP: EndCard.LAST_STEP, StepRunner.STEP_ENTERED: EndCard.LAST_STEP})
	make_hud()
	await wait_process_frames(2)
	_card()._show_at(60.0)


func _be_a_guest() -> void:
	NetManager._is_client = true
	multiplayer.multiplayer_peer = GuestPeer.new()


## What the host has done, as a guest is told it.
func _hear(changes: Dictionary[StringName, Variant]) -> void:
	Story.state.apply(changes)
	Story._messages._announce(changes)


func _hear_of_the_next() -> void:
	_hear({StoryState.CHAPTER: &"ch2", StoryState.STEP: &"walk_out"})


func _shown() -> Array[String]:
	var shown: Array[String] = []
	for child: Control in _card().get_node("%Choices").get_children():
		if child.visible:
			shown.append(child.get(&"text"))
	return shown


func _add_menu(open: bool) -> void:
	_menu = MENU_SCENE.instantiate()
	_menu.open_on_start = false
	add_child(_menu)
	if open:
		_menu.set_open(true)


func test_alone_one_is_asked_to_go_on() -> void:
	await _end()
	assert_eq(_shown(), ["GO ON TO COLD ACRE", "BACK TO THE MENU", "STAY HERE"] as Array[String])


func test_so_is_a_host_with_friends() -> void:
	assert_eq(NetManager.host_game(47837), OK)
	await _end()
	assert_eq(_shown(), ["GO ON TO COLD ACRE", "BACK TO THE MENU", "STAY HERE"] as Array[String])


func test_a_guest_is_told_that_the_host_decides() -> void:
	_be_a_guest()
	await _end()
	assert_eq(_shown(), [
		"The host decides when to go on to Cold Acre.", "BACK TO THE MENU", "STAY HERE",
	] as Array[String])
	assert_eq(_card().get_node("%Choices").marked(), EndChoices.Choice.TO_MENU)
	for key: Key in [KEY_W, KEY_A, KEY_S, KEY_D]:
		press_key(_card(), key)
		assert_true(_card().is_up(), "the menu, too, is only for who asks for it")


func test_after_the_last_chapter_nobody_is_asked() -> void:
	await _end(&"ch2")
	assert_eq(_shown(), ["BACK TO THE MENU", "STAY HERE"] as Array[String])


func test_only_a_clear_yes_takes_everyone_on() -> void:
	await _end()
	press_key(_card(), KEY_W)
	press_key(_card(), KEY_G)
	assert_true(_card().is_up())
	assert_eq(Story.state.flag(StoryState.CHAPTER), &"ch1", "a stray key moves nobody")
	press_key(_card(), KEY_ENTER)
	assert_eq(Story.state.flag(StoryState.CHAPTER), &"ch2")
	assert_eq(Story.state.flag(StoryState.STEP), &"walk_out")


func test_e_and_a_click_say_yes_too() -> void:
	await _end()
	press_key(_card(), KEY_E)
	assert_eq(Story.state.flag(StoryState.CHAPTER), &"ch2")
	await _end()
	(_card().get_node("%GoOn") as Button).pressed.emit()
	assert_eq(Story.state.flag(StoryState.CHAPTER), &"ch2")


func test_escape_goes_to_the_menu_whatever_is_marked() -> void:
	watch_signals(EventBus)
	await _end()
	press_key(_card(), KEY_ESCAPE)
	assert_signal_emit_count(EventBus, "menu_requested", 1)
	assert_eq(Story.state.flag(StoryState.CHAPTER), &"ch1")


func test_the_card_comes_down_and_the_black_is_up_in_the_same_frame() -> void:
	await _end()
	var seen: Array[bool] = []
	var look: Callable = func(chapter: StringName, _step: StringName) -> void:
		seen.append(chapter == &"ch2" and _opening().is_black())
	# What changes the light listens to the same signal.
	EventBus.story_step_changed.connect(look)
	press_key(_card(), KEY_ENTER)
	EventBus.story_step_changed.disconnect(look)
	assert_eq(seen, [true] as Array[bool])
	assert_false(_card().is_up())
	assert_false(GameState.menu_open, "the game has the mouse and the keys again")
	assert_eq(_opening().modulate.a, 1.0)


func test_a_guest_still_at_the_card_is_taken_along() -> void:
	_be_a_guest()
	await _end()
	assert_true(GameState.menu_open)
	_hear_of_the_next()
	assert_false(_card().is_up())
	assert_false(GameState.menu_open)
	assert_true(_opening().is_black())


func test_so_is_one_who_has_left_the_card() -> void:
	_be_a_guest()
	await _end()
	(_card().get_node("%Stay") as Button).pressed.emit()
	_hear_of_the_next()
	assert_true(_opening().is_black())
	_hear({StoryState.STEP: EndCard.LAST_STEP})
	assert_true(_card().is_up(), "and sees the end of the next one")


func test_an_open_menu_stays_open() -> void:
	_be_a_guest()
	await _end()
	_add_menu(true)
	_hear_of_the_next()
	assert_false(_card().is_up())
	await wait_process_frames(2)
	assert_true(_menu.is_open())
	assert_true(GameState.menu_open, "it still has the keys")
	assert_true(_opening().visible)
	assert_lt((parts.get_node(^"Cards") as CanvasLayer).layer, _menu.layer, "under the menu")


func test_one_who_went_to_the_menu_finds_no_card_after_it() -> void:
	_be_a_guest()
	await _end()
	_add_menu(false)
	press_key(_card(), KEY_ENTER)
	assert_true(_menu.is_open())
	_hear_of_the_next()
	assert_true(GameState.menu_open)
	_menu.set_open(false)
	await wait_process_frames(2)
	assert_false(GameState.menu_open)


func test_a_menu_over_the_card_has_the_keys_and_gives_them_back() -> void:
	# The host's session ends while everyone looks at the card, say.
	await _end()
	_add_menu(true)
	press_key(_card(), KEY_ENTER)
	press_key(_card(), KEY_ESCAPE)
	assert_true(_card().is_up())
	assert_eq(Story.state.flag(StoryState.CHAPTER), &"ch1", "Enter was meant for the menu")
	_menu.set_open(false)
	await wait_process_frames(2)
	assert_true(GameState.menu_open, "the card has the game again")
	assert_eq(_card().get_node("%Choices").marked(), EndChoices.Choice.GO_ON)
	press_key(_card(), KEY_ENTER)
	assert_eq(Story.state.flag(StoryState.CHAPTER), &"ch2")


func test_losing_the_mouse_in_a_browser_opens_the_menu_over_the_black() -> void:
	Story.state = StoryChapters.prepared(&"ch2")
	make_hud()
	_menu = MENU_SCENE.instantiate()
	_menu.open_on_start = false
	_menu.in_browser = true
	add_child(_menu)
	var pointer: BrowserPointer = _menu.find_children("*", "BrowserPointer", true, false)[0]
	pointer.set_held(true)
	pointer.set_held(false)
	assert_true(_menu.is_open())
	assert_true(_opening().is_black())
	assert_lt((parts.get_node(^"Cards") as CanvasLayer).layer, _menu.layer, "under the menu")
	_opening()._show_at(_opening().least_seconds)
	press_key(_opening(), KEY_W)
	_opening()._show_at(_opening().least_seconds + 0.1)
	assert_true(_opening().is_black(), "a key pressed in the menu does not lift it")


func test_a_chapter_started_from_the_menu_opens_on_black_at_once() -> void:
	Story.state = StoryChapters.prepared(&"ch2")
	make_hud()
	assert_true(_opening().is_black(), "before a single frame is drawn")
	var texts: Array = _opening().get_node("%Lines").get_children().map(
		func(line: Label) -> String: return line.text
	)
	assert_eq(texts, ["Marrable.", "Three vents sealed.", "Lived here: 412.", "Accounted for: 0."])


func test_the_first_chapter_opens_without() -> void:
	assert_false(_opening().visible)


func test_the_lines_come_one_by_one_and_then_it_lifts() -> void:
	Story.state = StoryChapters.prepared(&"ch2")
	make_hud()
	var card: OpeningCard = _opening()
	var level: Callable = func(index: int) -> float:
		return (card.get_node("%Lines").get_child(index) as Label).modulate.a
	card._show_at(card.first_line_seconds + card.line_fade_seconds)
	assert_eq([level.call(0), level.call(1)], [1.0, 0.0])
	card._show_at(card.least_seconds)
	assert_eq(level.call(3), 1.0, "all there before anyone can skip it")
	card._show_at(card.black_seconds - 0.05)
	assert_true(card.is_black())
	card._show_at(card.black_seconds)
	card._show_at(card.black_seconds + card.lift_seconds * 0.5)
	assert_almost_eq(card.modulate.a, 0.5, 0.01)
	card._show_at(card.black_seconds + card.lift_seconds)
	assert_false(card.visible)
	assert_gte(card.least_seconds, 3.0)


func test_a_key_lifts_it_but_not_before_it_could_be_read() -> void:
	Story.state = StoryChapters.prepared(&"ch2")
	make_hud()
	var card: OpeningCard = _opening()
	card._show_at(1.0)
	press_key(card, KEY_W)
	card._show_at(card.least_seconds)
	assert_true(card.is_black(), "too soon to count")
	press_key(card, KEY_W, true)
	card._show_at(card.least_seconds + 0.1)
	assert_true(card.is_black(), "a key held down")
	press_key(card, KEY_W)
	card._show_at(card.least_seconds + 0.2)
	assert_false(card.is_black())


func test_it_waits_for_the_ground_but_not_for_ever() -> void:
	var ground: ChunkManager = ChunkManager.new()
	add_child_autofree(ground)
	ground.set_process(false)
	ground.set_physics_process(false)
	ground.is_covered = true
	Story.state = StoryChapters.prepared(&"ch2")
	make_hud()
	var card: OpeningCard = _opening()
	card._show_at(card.black_seconds + 1.0)
	assert_true(card.is_black())
	card._show_at(card.most_seconds)
	assert_false(card.is_black())
	card._play(["Again."])
	card._show_at(card.black_seconds + 1.0)
	ground.is_covered = false
	card._show_at(card.black_seconds + 1.1)
	assert_false(card.is_black())


func test_one_who_joins_later_or_goes_on_alone_is_not_shown_it() -> void:
	Story.state = StoryChapters.prepared(&"ch2")
	Story.state.apply({StepRunner.STEP_ENTERED: &"walk_out"})
	make_hud()
	assert_false(_opening().visible, "its host left: the moment is forgotten")
	Story.state = StoryState.new()
	make_hud()
	_be_a_guest()
	NetManager.clock.reset()
	_hear({
		StoryState.CHAPTER: &"ch2", StoryState.STEP: &"walk_out",
		StepRunner.STEP_ENTERED: &"walk_out", StepRunner.STEP_MOMENT: 1.0,
	})
	assert_false(_opening().visible, "it cannot tell how long ago that was")


func test_a_guest_does_not_open_the_story_it_came_from() -> void:
	Story.state = StoryChapters.prepared(&"ch2")
	_be_a_guest()
	make_hud()
	assert_false(_opening().visible)
