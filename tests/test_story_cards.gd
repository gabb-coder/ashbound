extends StoryScreenCase
## The end card for whoever has come to a chapter's end, and the card for a
## player whose host has left. Going on: test_going_on.gd.


func _card() -> EndCard:
	return parts.end_card


## Goes to the chapter's end and lets the card run for `seconds`.
func _end(seconds: float) -> void:
	await wait_process_frames(2)
	go_to(&"end_card")
	_card()._show_at(seconds)


func _lines() -> Array:
	return _card().get_node("%Lines").get_children().map(
		func(line: Label) -> String: return line.text
	)


func _marked() -> Control:
	return get_viewport().gui_get_focus_owner()


func test_the_end_comes_with_its_step_and_counts_as_a_menu() -> void:
	await wait_process_frames(2)
	assert_false(_card().is_up())
	assert_false(GameState.menu_open)
	go_to(&"end_card")
	assert_true(_card().is_up())
	assert_true(_card().visible)
	assert_true(GameState.menu_open, "the body stands still, the mouse is free")
	assert_eq((_card().get_node("%Heading") as Label).text, "MARRABLE")
	assert_eq(_lines(), ["Lived here: 412.", "Accounted for: 0."])


func test_the_lines_come_one_at_a_time_and_then_the_choices() -> void:
	await _end(0.0)
	var card: EndCard = _card()
	var shown: Callable = func() -> Array:
		return card.get_node("%Lines").get_children().map(
			func(line: Label) -> bool: return line.modulate.a == 1.0
		)
	assert_eq((card.get_node("%Black") as ColorRect).color.a, 0.0)
	card._show_at(card.black_seconds)
	assert_eq((card.get_node("%Black") as ColorRect).color.a, 1.0)
	card._show_at(card.first_line_seconds + card.line_gap_seconds + card.line_fade_seconds)
	assert_eq(shown.call(), [true, false])
	assert_false((card.get_node("%Choices") as Control).visible)
	card._show_at(card._choices_at() + card.line_fade_seconds)
	assert_eq(shown.call(), [true, true])
	assert_eq(_marked(), card.get_node("%GoOn"))


func test_a_key_too_soon_is_not_an_answer() -> void:
	watch_signals(EventBus)
	await _end(1.0)
	press_key(_card(), KEY_W)
	assert_false(_card().get_node("%Choices").visible)
	_card()._show_at(_card().deaf_seconds)
	press_key(_card(), KEY_W, true)
	assert_false(_card().get_node("%Choices").visible, "a key held down")
	press_key(_card(), KEY_W)
	assert_true(_card().get_node("%Choices").visible, "shows the rest at once")
	press_key(_card(), KEY_W)
	assert_true(_card().is_up(), "pressed twice in a row")
	assert_signal_not_emitted(EventBus, "menu_requested")


func test_at_the_storys_end_any_key_goes_to_the_menu() -> void:
	watch_signals(EventBus)
	Story.state = StoryChapters.prepared(&"ch2")
	await _end(60.0)
	assert_eq(_marked(), _card().get_node("%ToMenu"))
	press_key(_card(), KEY_SHIFT)
	assert_true(_card().is_up(), "that says nothing")
	press_key(_card(), KEY_G)
	assert_false(_card().is_up())
	assert_signal_emit_count(EventBus, "menu_requested", 1)


func test_staying_gives_the_game_back_and_the_card_does_not_return() -> void:
	watch_signals(EventBus)
	await _end(60.0)
	(_card().get_node("%Stay") as Button).grab_focus()
	press_key(_card(), KEY_DOWN)
	assert_true(_card().is_up(), "that moves the mark")
	press_key(_card(), KEY_ENTER)
	assert_false(_card().is_up())
	assert_false(GameState.menu_open)
	assert_signal_not_emitted(EventBus, "menu_requested")
	Story.change({&"crew.fallen": 1})
	await wait_process_frames(2)
	assert_false(_card().is_up())
	await wait_seconds(_card().leave_seconds + 0.1)
	assert_false(_card().visible)
	make_hud()
	await wait_process_frames(2)
	assert_false(_card().is_up(), "nor in a scene put in place later")


func test_one_who_joins_at_the_end_is_shown_it() -> void:
	Story.state.apply({StepRunner.STEP: &"end_card"})
	make_hud()
	await wait_process_frames(2)
	assert_true(_card().is_up())


func test_another_story_has_its_own_end() -> void:
	await _end(60.0)
	_card().get_node("%Stay").pressed.emit()
	Story.state = StoryState.new_story(&"ch1")
	make_hud()
	await wait_process_frames(2)
	go_to(&"end_card")
	assert_true(_card().is_up())


func test_it_waits_for_an_open_menu() -> void:
	await wait_process_frames(2)
	GameState.menu_open = true
	go_to(&"end_card")
	assert_false(_card().is_up())
	GameState.menu_open = false
	await wait_process_frames(2)
	assert_true(_card().is_up())
	assert_true(GameState.menu_open)
	GameState.menu_open = false
	await wait_process_frames(2)
	assert_true(GameState.menu_open, "a menu closing over it gives it the game")


func test_going_with_its_scene_it_gives_the_game_back() -> void:
	await _end(0.0)
	hud.free()
	assert_false(GameState.menu_open)


func test_one_whose_host_left_is_told_and_the_dark_lifts() -> void:
	Story.host_left_card = true
	make_hud()
	var card: HostLeftCard = parts.host_left_card
	assert_true(card.visible)
	assert_false(Story.host_left_card, "told once")
	assert_eq((card.get_node("%Dark") as ColorRect).color.a, 1.0)
	card._show_at(card.dark_seconds + card.lift_seconds)
	assert_eq((card.get_node("%Dark") as ColorRect).color.a, 0.0)
	assert_eq((card.get_node("%Notice") as Control).modulate.a, 1.0, "stays to be read")
	card._show_at(60.0)
	assert_false(card.visible)


func test_nobody_else_is_told() -> void:
	assert_false(parts.host_left_card.visible)


func test_the_two_cards_do_not_come_at_once() -> void:
	Story.state.apply({StepRunner.STEP: &"end_card"})
	Story.host_left_card = true
	make_hud()
	await wait_process_frames(2)
	assert_false(_card().is_up())
	parts.host_left_card._show_at(60.0)
	assert_true(_card().is_up())
