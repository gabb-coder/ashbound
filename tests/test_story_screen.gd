extends StoryScreenCase
## The story on the HUD: there only in the story; the printer strip, the
## order with its mark on the compass, and the title card.

const SLEDGE_AT: Vector3 = Vector3(30.0, 0.0, 0.0)

var _ticks: int = 0


func before_each() -> void:
	super()
	_ticks = 0
	EventBus.noise_made.connect(_note_tick)


func after_each() -> void:
	EventBus.noise_made.disconnect(_note_tick)
	super()


func _note_tick(_sound: SoundSet, _at: Vector3, _loudness: float, maker: int) -> void:
	assert_eq(maker, NetManager.local_player_id(), "heard in the player's own head")
	_ticks += 1


func _compass() -> HudCompass:
	return hud.get_node("Root/Compass")


func _place(id: StringName, at: Vector3) -> Node3D:
	var place: Node3D = Node3D.new()
	place.add_to_group(ObjectiveLine.PLACE_GROUP)
	place.set_meta(ObjectiveLine.PLACE_ID, id)
	add_child_autofree(place)
	place.global_position = at
	return place


func _camera() -> Camera3D:
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	return camera


## The line's own time is the session clock's, so a test puts its beginning
## where it wants it.
func _print_line(id: StringName, seconds_ago: float) -> void:
	EventBus.story_line_started.emit(id, NetManager.session_time() - seconds_ago)


func test_free_roam_has_none_of_it() -> void:
	assert_not_null(parts)
	GameState.world_kind = GameState.WorldKind.FREE
	assert_null(story_hud().get_parts())
	assert_eq(story_hud().get_child_count(), 0)
	make_hud()
	assert_null(parts)
	assert_false(_compass().has_goal())


func test_a_guest_is_shown_the_story_as_it_learns_of_it() -> void:
	GameState.world_kind = GameState.WorldKind.FREE
	make_hud()
	GameState.world_kind = GameState.WorldKind.STORY
	assert_not_null(story_hud().get_parts())


func test_a_guest_takes_nothing_of_its_own_story_along() -> void:
	_print_line(&"rim_station", 0.0)
	NetManager._is_client = true
	EventBus.session_started.emit()
	NetManager._is_client = false
	assert_ne(story_hud().get_parts(), parts)
	assert_null(story_hud().get_parts().printer.get_line())


func test_hosting_leaves_what_is_shown() -> void:
	EventBus.session_started.emit()
	assert_eq(story_hud().get_parts(), parts)


func test_a_chapter_with_a_name_from_elsewhere_is_no_chapter() -> void:
	assert_eq(StoryHud.current_chapter().id, &"ch1")
	for id: StringName in [&"", &"nowhere", &"../content/ch1"]:
		Story.state.values[StoryState.CHAPTER] = id
		assert_null(StoryHud.current_chapter(), id)


func test_a_line_is_printed_letter_by_letter() -> void:
	assert_false(parts.printer.visible)
	_print_line(&"walk_softly", 0.5)
	var expected: int = floori(0.5 * parts.printer.letters_per_second)
	assert_true(parts.printer.visible)
	assert_almost_eq(parts.printer.get_printed_text().length(), expected, 2)
	assert_eq((parts.printer.get_node("%Speaker") as Label).text, "PASK")


func test_a_line_is_out_in_full_well_before_it_goes() -> void:
	var chapter: ChapterData = StoryHud.current_chapter()
	for line: StoryLine in chapter.lines:
		var print: LinePrint = LinePrint.new(line.text, parts.printer.letters_per_second, 3)
		assert_true(print.is_done_at(line.hold_seconds * 0.5), line.id)


func test_a_line_goes_when_its_time_is_over() -> void:
	var hold: float = StoryHud.current_chapter().get_line(&"walk_softly").hold_seconds
	_print_line(&"walk_softly", hold - 0.05)
	assert_eq(parts.printer.get_printed_text(), "Walk softly. Count what you find.")
	await wait_until(func() -> bool: return parts.printer.get_line() == null, 3.0)
	assert_null(parts.printer.get_line())
	assert_false(parts.printer.visible)


func test_a_line_heard_of_too_late_is_not_printed() -> void:
	_print_line(&"walk_softly", 60.0)
	assert_null(parts.printer.get_line())
	assert_false(parts.printer.visible)


func test_a_line_heard_of_too_late_leaves_the_one_being_printed() -> void:
	_print_line(&"rim_station", 0.5)
	_print_line(&"walk_softly", 60.0)
	assert_true(parts.printer.get_printed_text().begins_with("Rim Station"))
	assert_true(parts.printer.visible)


func test_a_line_still_to_come_waits() -> void:
	_print_line(&"walk_softly", -0.3)
	assert_false(parts.printer.visible)
	await wait_until(func() -> bool: return parts.printer.visible, 3.0)
	assert_true(parts.printer.visible)


func test_the_printer_ticks_as_letters_come_and_not_for_those_missed() -> void:
	parts.printer._tick = SoundSet.new()
	_print_line(&"walk_softly", 60.0 / parts.printer.letters_per_second)
	await wait_seconds(0.15)
	assert_eq(_ticks, 0, "all of it was out already")
	_print_line(&"rim_station", 0.0)
	var text: String = parts.printer.get_line().text
	await wait_until(
		func() -> bool: return parts.printer.get_printed_text() == text, 4.0
	)
	# One for every three letters; a few fall on gaps, or in one long frame.
	assert_between(_ticks, floori(text.length() / 6.0), ceili(text.length() / 3.0))


func test_the_order_is_the_steps_and_changes_with_the_job() -> void:
	go_to(&"lid_two")
	await wait_process_frames(2)
	assert_eq(parts.objective.get_text(), "FETCH A LID FOR VENT TWO")
	Story.set_carry(&"lid.a", 7, Vector3.ZERO, 0.0)
	await wait_process_frames(2)
	assert_eq(parts.objective.get_text(), "TAKE THE LID TO VENT TWO", "whoever has it")
	Story.set_carry(&"lid.a", 0, Vector3.ZERO, 0.0)
	await wait_process_frames(2)
	assert_eq(parts.objective.get_text(), "FETCH A LID FOR VENT TWO", "put down again")
	Story.change({&"vent.two": StoryState.LID_SET})
	await wait_process_frames(2)
	assert_eq(parts.objective.get_text(), "PACK CLAY ROUND THE LID")
	assert_true(parts.objective.visible)


func test_no_order_shows_nothing() -> void:
	go_to(&"end_card")
	await wait_process_frames(2)
	assert_eq(parts.objective.get_text(), "")
	assert_false(parts.objective.visible)


func test_the_order_makes_way_for_the_notice_that_the_host_is_silent() -> void:
	await wait_process_frames(2)
	assert_true(parts.objective.visible)
	EventBus.host_silent_changed.emit(true)
	await wait_process_frames(2)
	assert_false(parts.objective.visible)
	EventBus.host_silent_changed.emit(false)
	await wait_process_frames(2)
	assert_true(parts.objective.visible)


func test_the_compass_marks_the_way_to_the_place() -> void:
	_camera()
	await wait_process_frames(2)
	assert_false(_compass().has_goal(), "the sledge is not there")
	assert_eq(parts.objective.get_distance(), -1)
	var sledge: Node3D = _place(&"sledge", SLEDGE_AT)
	_place(&"vent.two", Vector3(0.0, 0.0, -12.0))
	await wait_process_frames(2)
	assert_true(_compass().has_goal())
	assert_eq(parts.objective.get_distance(), 30)
	sledge.position = Vector3(0.0, 0.0, -50.0)
	await wait_process_frames(2)
	assert_almost_eq(_compass().get_goal_offset(), 0.0, 0.01, "straight ahead")
	go_to(&"lid_two")
	Story.set_carry(&"lid.a", 7, Vector3.ZERO, 0.0)
	await wait_process_frames(2)
	assert_eq(parts.objective.get_distance(), 12)
	_place(&"peg", Vector3(0.0, 0.0, 19.0))
	go_to(&"peg")
	await wait_process_frames(2)
	assert_eq(parts.objective.get_distance(), 19, "nobody is to miss her fall")
	assert_eq(parts.objective.get_text(), "LOOK BACK TO PEG")
	Story.change({&"vent.five": StoryState.LID_LIDDED})
	go_to(&"lid_five")
	await wait_process_frames(2)
	assert_false(_compass().has_goal(), "that order names no place")


func test_the_mark_stays_at_the_end_of_the_strip_for_what_is_behind() -> void:
	var compass: HudCompass = _compass()
	compass.point_at(20.0)
	assert_almost_eq(compass.get_goal_offset(), 20.0 * compass.pixels_per_degree, 0.01)
	compass.point_at(340.0)
	assert_almost_eq(compass.get_goal_offset(), -20.0 * compass.pixels_per_degree, 0.01)
	compass.point_at(150.0)
	assert_almost_eq(compass.get_goal_offset(), compass.size.x * 0.5 - compass.goal_size, 0.01)
	compass.point_at(200.0)
	assert_almost_eq(compass.get_goal_offset(), -compass.size.x * 0.5 + compass.goal_size, 0.01)


func test_the_title_comes_once_as_the_crew_reaches_the_yard() -> void:
	parts.title_card.fade_in_seconds = 0.05
	parts.title_card.hold_seconds = 0.2
	parts.title_card.fade_out_seconds = 0.05
	assert_false(parts.title_card.visible)
	go_to(&"lid_two")
	assert_true(parts.title_card.visible)
	assert_eq(parts.title_card.get_title(), "THE LID")
	await wait_seconds(0.5)
	assert_false(parts.title_card.visible)
	go_to(&"lid_five")
	assert_false(parts.title_card.visible)


func test_each_chapter_says_which_step_brings_its_title() -> void:
	Story.state = StoryChapters.prepared(&"ch2")
	go_to(&"lid_two")
	assert_false(parts.title_card.visible)
	go_to(&"fallen_man")
	assert_true(parts.title_card.visible)
	assert_eq(parts.title_card.get_title(), "COLD ACRE")


func test_the_title_does_not_come_for_a_step_that_is_old() -> void:
	go_to(&"lid_two", {}, 30.0)
	assert_false(parts.title_card.visible)


func test_a_guest_who_does_not_know_the_time_yet_gets_no_title() -> void:
	Story.state.apply({StepRunner.STEP: &"lid_two", StepRunner.STEP_MOMENT: 0.0})
	Story.state.values[StepRunner.STEP_MOMENT] = NetManager.session_time()
	NetManager._is_client = true
	NetManager.clock.reset()
	EventBus.story_step_changed.emit(&"ch1", &"lid_two")
	NetManager._is_client = false
	assert_false(parts.title_card.visible)


## Whatever the story shows while playing leaves the middle of the screen, and
## what the HUD already has there, alone.
func test_nothing_covers_the_crosshair_or_the_rest_of_the_hud() -> void:
	_print_line(&"rim_station", 1.0)
	go_to(&"lid_two")
	await wait_process_frames(2)
	var middle: Vector2 = parts.size * 0.5
	var round_crosshair: Rect2 = Rect2(middle - Vector2.ONE * 90.0, Vector2.ONE * 180.0)
	var overlay: HudDownedOverlay = hud.get_node("Vitals/DownedOverlay")
	var foot: float = middle.y + overlay.detail_offset
	for part: Control in [parts.printer, parts.objective, parts.title_card]:
		assert_true(part.visible, part.name)
		assert_false(part.get_global_rect().intersects(round_crosshair), part.name)
		assert_true(Rect2(Vector2.ZERO, parts.size).encloses(part.get_global_rect()), part.name)
	assert_gt(parts.printer.get_global_rect().position.y, foot, "clear of the revive prompt")
	for path: String in ["Vitals/HealthPanel", "Root/AmmoPanel", "Root/SquadList"]:
		var panel: Control = hud.get_node(path)
		assert_false(panel.get_global_rect().intersects(parts.printer.get_global_rect()), path)
		assert_false(panel.get_global_rect().intersects(parts.objective.get_global_rect()), path)
