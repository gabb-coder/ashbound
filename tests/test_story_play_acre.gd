extends GutTest
## Chapter 2 played through without the game (AcrePlaythrough): nothing may
## stall and nothing be missed that the ending needs, however the crew goes
## about it, whoever falls and whoever leaves.

const STEP_ORDER: Array[StringName] = [
	&"walk_out", &"fallen_man", &"uphill", &"house", &"tile_yard", &"marks", &"note", &"wind",
	&"end_card",
]
## What Pask makes of the note, and the note: the ending needs them.
const NOTE_LINES: Array[StringName] = [
	&"note_walking", &"note_seven", &"still_alive", &"day_twelve",
]
const WAYS: Array[AcrePlaythrough.Way] = [
	AcrePlaythrough.Way.STRAIGHT, AcrePlaythrough.Way.HASTY, AcrePlaythrough.Way.NOTE_FIRST,
]
## How far from a man those who wake at him lie at most, m.
const WAKE_REACH: float = 8.0
const LONG_ENOUGH: float = 900.0
## How long into a step the host leaves, and the clock of whoever plays on, s.
const LEFT: Array[Vector2] = [Vector2(0.0, 9000.0), Vector2(7.0, 2.0), Vector2(25.0, 9000.0)]
const RAISE_HIM: String = "This one is silent. Stand him up."


func _play(way: AcrePlaythrough.Way = AcrePlaythrough.Way.STRAIGHT) -> AcrePlaythrough:
	var play: AcrePlaythrough = AcrePlaythrough.new()
	play.way = way
	return play


func _assert_ends(play: AcrePlaythrough, what: String) -> void:
	assert_true(
		play.play_to(&"end_card", LONG_ENOUGH), "%s: stopped at %s" % [what, play.state.flag(&"step")])


func test_played_through_from_start_to_end_card() -> void:
	var play: AcrePlaythrough = _play()
	_assert_ends(play, "straight")
	assert_eq(play.steps_seen, STEP_ORDER)
	assert_eq(play.lines_said, [
		&"too_far", &"coats_gone", &"one_of_them", &"note_walking", &"note_seven",
		&"still_alive", &"day_twelve",
	] as Array[StringName])
	for hint: StringName in [&"silent_hint", &"hooks_hint", &"noise_hint"]:
		assert_ne(play.state.flag(StoryCue.flag_key(hint)), StoryCue.FIRED, "nobody was stuck")
	gut.p("Straight: %.0f s" % play.now)


func test_a_crew_that_runs_past_everything_still_gets_to_the_end() -> void:
	var play: AcrePlaythrough = _play(AcrePlaythrough.Way.HASTY)
	_assert_ends(play, "hasty")
	assert_eq(play.steps_seen, STEP_ORDER, "every step begins, if only for a moment")
	assert_eq(play.state.flag(&"man.three"), &"down", "he was left lying")
	assert_eq(play.lines_said.slice(-4), NOTE_LINES)
	gut.p("Hasty: %.0f s" % play.now)


## It goes by at a run: he, the house and the coat are over before they began.
func test_the_note_read_first_leaves_out_only_what_makes_no_sense_any_more() -> void:
	var play: AcrePlaythrough = _play(AcrePlaythrough.Way.NOTE_FIRST)
	_assert_ends(play, "note first")
	assert_eq(play.steps_seen, STEP_ORDER)
	assert_eq(play.lines_dropped, [&"coats_gone", &"one_of_them"] as Array[StringName])
	assert_eq(play.lines_said, [&"too_far"] + NOTE_LINES as Array[StringName])
	for line: StoryLine in play.chapter.lines:
		assert_eq(play.state.flag(StoryLine.flag_key(line.id)), StoryLine.SAID, line.id)
	assert_eq(play.state.flag(&"coat"), &"unseen")


func test_nobody_moving_stays_where_they_are_and_loses_nothing() -> void:
	var play: AcrePlaythrough = _play(AcrePlaythrough.Way.STILL)
	assert_false(play.play_to(&"fallen_man", 300.0), "it waits for them")
	play.way = AcrePlaythrough.Way.STRAIGHT
	_assert_ends(play, "after five minutes")


## Nobody leaves the farm: the wind has blown long enough after two minutes.
func test_nobody_moving_in_the_wind_ends_the_chapter_all_the_same() -> void:
	var play: AcrePlaythrough = _play()
	assert_true(play.play_to(&"wind"))
	play.way = AcrePlaythrough.Way.STILL
	var began: float = play.now
	_assert_ends(play, "still in the wind")
	assert_almost_eq(play.now - began, 120.0, 0.5)


func test_the_wind_is_heard_even_by_those_who_were_already_away() -> void:
	var play: AcrePlaythrough = _play()
	play.play_to(&"wind")
	var began: float = play.now
	play.at = play.chapter.places.at[&"man.on"]
	_assert_ends(play, "away")
	assert_almost_eq(play.now - began, 12.0, 0.5)


## The wind rises with the last word, and the crew is sent on 6 s into it.
func test_the_wind_waits_for_the_last_word_but_not_for_ever() -> void:
	var play: AcrePlaythrough = _play()
	play.play_to(&"wind")
	var said_at: float = play.line_times[&"day_twelve"]
	var last: StoryLine = play.chapter.get_line(&"day_twelve")
	var rose_at: float = play.state.get_value(&"cue.wind.at")
	assert_between(rose_at - said_at, last.hold_seconds, last.hold_seconds + 1.0)
	assert_almost_eq(play.step_times[&"wind"] - rose_at, 6.0, 0.2)
	play = _play()
	play.play_to(&"note")
	play.is_restless = true
	play.play_to(&"wind")
	assert_almost_eq(play.step_times[&"wind"] - play.step_times[&"note"], 60.0, 0.5)
	play.play_for(0.3)
	assert_eq(play.state.flag(&"cue.wind"), StoryCue.FIRED, "and it blows, lines or none")
	_assert_ends(play, "restless")


func test_the_hints_come_to_those_who_are_stuck_and_only_then() -> void:
	var play: AcrePlaythrough = _play()
	play.hesitates = 60.0
	play.play_to(&"tile_yard")
	assert_has(play.orders, RAISE_HIM)
	assert_has(play.orders, "Look at the coat hooks.")
	play.hesitates = 120.0
	play.play_to(&"marks")
	assert_has(play.orders, "Make a noise somewhere else.")
	assert_eq(play.orders.back(), "Make a noise somewhere else.")
	assert_almost_eq(float(play.state.get_value(&"cue.noise_hint.at"))
		- play.step_times[&"tile_yard"], 90.0, 0.3)


func test_the_hint_goes_once_it_is_done() -> void:
	var play: AcrePlaythrough = _play()
	play.hesitates = 60.0
	play.play_to(&"fallen_man")
	play.play_for(45.0)
	var step: StoryStep = play.chapter.get_step(&"fallen_man")
	assert_eq(step.objective_text(play.state), RAISE_HIM)
	play.state.apply({&"man.three": &"up"})
	assert_ne(step.objective_text(play.state), RAISE_HIM)
	var yard: StoryStep = play.chapter.get_step(&"tile_yard")
	play.state.apply({&"cue.noise_hint": StoryCue.FIRED, &"tin": &"silent"})
	assert_eq(yard.objective_text(play.state), "Make a noise somewhere else.")
	play.state.apply({&"tin": &"rung"})
	assert_eq(yard.objective_text(play.state), yard.objective)


func test_no_noise_hint_for_those_who_have_rung_the_tin() -> void:
	var play: AcrePlaythrough = _play()
	play.play_to(&"tile_yard")
	play.state.apply({&"tin": &"rung"})
	play.hesitates = 120.0
	play.play_to(&"marks")
	assert_ne(play.state.flag(&"cue.noise_hint"), StoryCue.FIRED)


## One look at the hooks in passing does not end the search of the house.
func test_a_glance_at_the_hooks_is_not_a_look() -> void:
	var play: AcrePlaythrough = _play()
	play.play_to(&"house")
	while play.state.flag(&"cue.hooks_seen") != StoryCue.FIRED:
		play.tick()
	play.play_for(1.0)
	play.at += Vector3(-20.0, 0.0, 0.0)
	play.way = AcrePlaythrough.Way.STILL
	play.play_for(5.0)
	assert_eq(play.state.flag(&"step"), &"house")
	assert_eq(play.state.flag(&"cue.hooks_seen"), StoryCue.READY, "and may be looked at again")
	play.way = AcrePlaythrough.Way.STRAIGHT
	assert_true(play.play_to(&"tile_yard"))
	assert_eq(play.times_called[&"cue.hooks_seen"], 2)


func test_pask_leaves_a_silence_after_the_coats() -> void:
	var play: AcrePlaythrough = _play()
	play.play_to(&"tile_yard")
	play.way = AcrePlaythrough.Way.NOTE_FIRST
	play.play_for(1.5)
	assert_has(play.lines_said, &"coats_gone")
	play.at = play.chapter.places.at[&"man.tag"]
	play.play_to(&"wind")
	var over: float = play.line_times[&"coats_gone"] + 5.0
	assert_gte(play.line_times[&"note_walking"], over + 12.0)
	assert_eq(play.lines_said.slice(-4), NOTE_LINES, "and all of the note is still read")


## At each step, everyone falls, at the start of it and some way in.
func test_everybody_falling_at_any_step_still_ends_the_chapter() -> void:
	for way: AcrePlaythrough.Way in WAYS:
		for step: StringName in STEP_ORDER.slice(0, -1):
			for wait: float in [0.0, 12.0]:
				var play: AcrePlaythrough = _play(way)
				play.play_to(step)
				play.play_for(wait)
				play.fall()
				var what: String = "way %d, %s, %d s in" % [way, step, wait]
				_assert_ends(play, what)
				assert_eq(play.lines_said.size() + play.lines_dropped.size(),
					play.chapter.lines.size(), what)
				for line: StringName in NOTE_LINES:
					assert_eq(play.lines_said.count(line), 1, "%s: %s" % [what, line])


func test_whoever_falls_wakes_at_the_last_man_who_stands() -> void:
	var play: AcrePlaythrough = _play()
	var woken: Dictionary[StringName, StringName] = {
		&"fallen_man": &"man.two", &"uphill": &"man.three", &"house": &"man.ledge",
		&"marks": &"man.ledge", &"wind": &"man.ledge",
	}
	for step: StringName in woken:
		assert_true(play.play_to(step), step)
		play.fall()
		play.play_for(AcrePlaythrough.FALLEN_SECONDS + 0.05)
		assert_lt(play.distance_to(woken[step]), WAKE_REACH, "%s: %s" % [step, play.at])


## Those who ran past him wake at the last one they came by, not at him.
func test_he_is_no_place_to_wake_at_while_he_lies() -> void:
	var play: AcrePlaythrough = _play()
	play.hesitates = 1000.0
	play.play_to(&"fallen_man")
	play.play_for(20.0)
	play.fall()
	play.play_for(AcrePlaythrough.FALLEN_SECONDS + 0.05)
	assert_lt(play.distance_to(&"man.two"), WAKE_REACH)


func test_every_step_can_be_started_from_and_finished() -> void:
	for way: AcrePlaythrough.Way in WAYS:
		for index: int in STEP_ORDER.size() - 1:
			var play: AcrePlaythrough = _play(way)
			play.state.apply(play.chapter.first_step().enter_changes)
			play.state.apply({&"step": STEP_ORDER[index]})
			play.at = StoryStarts.start_point(play.chapter, play.state, 0)
			assert_true(play.play_to(STEP_ORDER[index + 1], LONG_ENOUGH),
				"way %d from %s" % [way, STEP_ORDER[index]])


## A guest carries on from its copy with a clock behind the old one, or ahead
## of it, and wakes at the last place reached.
func test_a_host_leaving_at_any_moment_leaves_a_chapter_that_ends() -> void:
	for way: AcrePlaythrough.Way in WAYS:
		for step: StringName in STEP_ORDER.slice(0, -1):
			for left: Vector2 in LEFT:
				var play: AcrePlaythrough = _play(way)
				play.play_to(step)
				play.play_for(left.x)
				play.change_host(left.y)
				var what: String = "way %d, %s, %d s in, clock %d" % [way, step, left.x, left.y]
				_assert_ends(play, what)
				for line: StringName in NOTE_LINES:
					assert_eq(play.lines_said.count(line), 1, "%s: %s" % [what, line])
