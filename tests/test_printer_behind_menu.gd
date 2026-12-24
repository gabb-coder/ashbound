extends StoryScreenCase
## The printer strip while the menu, or the black a chapter opens on, covers
## it: nothing is lost behind it.

var _ticks: int = 0


func before_each() -> void:
	super()
	_ticks = 0
	EventBus.noise_made.connect(_note_tick)


func after_each() -> void:
	EventBus.noise_made.disconnect(_note_tick)
	super()


func _note_tick(_sound: SoundSet, _at: Vector3, _loudness: float, _maker: int) -> void:
	_ticks += 1


func _print_line(id: StringName, seconds_ago: float) -> void:
	EventBus.story_line_started.emit(id, NetManager.session_time() - seconds_ago)


func _frames(count: int) -> void:
	await wait_process_frames(count)


func test_a_line_stands_still_behind_the_menu() -> void:
	_print_line(&"walk_softly", 0.3)
	await _frames(1)
	var line: StoryLine = parts.printer.get_line()
	GameState.menu_open = true
	await _frames(1)
	var printed: String = parts.printer.get_printed_text()
	_ticks = 0
	await wait_seconds(0.6)
	assert_eq(parts.printer.get_printed_text(), printed)
	assert_eq(_ticks, 0, "nor is it heard")
	GameState.menu_open = false
	await wait_seconds(0.3)
	assert_eq(parts.printer.get_line(), line)
	assert_gt(parts.printer.get_printed_text().length(), printed.length(), "and goes on from there")
	assert_gt(_ticks, 0)


func test_lines_that_come_behind_the_menu_are_printed_in_turn_after_it() -> void:
	GameState.menu_open = true
	_print_line(&"walk_softly", 0.0)
	_print_line(&"start_with_two", 0.0)
	_print_line(&"rim_station", 60.0)
	await _frames(3)
	assert_null(parts.printer.get_line())
	GameState.menu_open = false
	await _frames(2)
	assert_eq(parts.printer.get_line().id, &"walk_softly")
	_print_line(&"heard_that", 0.0)
	await _frames(2)
	assert_eq(parts.printer.get_line().id, &"walk_softly", "what comes now waits its turn too")
	for id: StringName in [&"start_with_two", &"heard_that"]:
		parts.printer._starts_at -= parts.printer.get_line().hold_seconds + 1.0
		await _frames(3)
		assert_eq(parts.printer.get_line().id, id)
	parts.printer._starts_at -= parts.printer.get_line().hold_seconds + 1.0
	await _frames(3)
	assert_null(parts.printer.get_line(), "the one that was long over is not printed")
	_print_line(&"walk_softly", 0.0)
	_print_line(&"rim_station", 0.0)
	assert_eq(parts.printer.get_line().id, &"rim_station", "back to the host's word")


func test_nothing_is_made_up_for_after_the_end_card() -> void:
	GameState.menu_open = true
	_print_line(&"walk_softly", 0.0)
	await _frames(2)
	go_to(EndCard.LAST_STEP)
	await _frames(2)
	GameState.menu_open = false
	await _frames(2)
	assert_null(parts.printer.get_line())


func test_a_line_waits_until_the_black_of_the_opening_is_gone() -> void:
	parts.opening_card.show()
	parts.opening_card.set_process(false)
	_print_line(&"walk_softly", 0.0)
	await _frames(3)
	assert_null(parts.printer.get_line())
	assert_eq(_ticks, 0, "nor is it heard")
	parts.opening_card.hide()
	await _frames(2)
	assert_eq(parts.printer.get_line().id, &"walk_softly")
