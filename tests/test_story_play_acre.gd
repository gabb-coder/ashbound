extends AcrePlayCase
## Chapter 2 played through without the game: nothing may stall and nothing be
## missed, however the crew goes about it. Falling, parting and losing the
## host: test_story_play_acre_troubles.gd.

## Pask's answer about the coat is due so long after the marks are found, s.
const ANSWER_DUE: float = 6.0
const RAISE_HIM: String = "This one is silent. Stand him up."


func test_played_through_from_start_to_end_card() -> void:
	var play: AcrePlaythrough = _play()
	_assert_ends(play, "straight")
	assert_eq(play.steps_seen, STEP_ORDER)
	assert_eq(play.lines_said, LINES)
	for hint: StringName in [&"silent_hint", &"hooks_hint", &"noise_hint"]:
		assert_ne(play.state.flag(StoryCue.flag_key(hint)), StoryCue.FIRED, "nobody was stuck")
	gut.p("Straight: %.0f s" % play.now)


func test_a_crew_that_runs_past_everything_still_gets_to_the_end() -> void:
	var play: AcrePlaythrough = _play(AcrePlaythrough.Way.HASTY)
	_assert_ends(play, "hasty")
	assert_eq(play.steps_seen, STEP_ORDER, "every step begins, if only for a moment")
	assert_eq(play.state.flag(&"man.three"), &"down", "he was left lying")
	assert_eq(play.lines_said, LINES)
	gut.p("Hasty: %.0f s" % play.now)


## He stands in plain sight of the ledge, after a walk along such men.
func test_the_note_read_first_leaves_out_nothing() -> void:
	var play: AcrePlaythrough = _play(AcrePlaythrough.Way.NOTE_FIRST)
	assert_true(play.play_to(&"house"))
	while play.state.flag(&"note.tag") != &"read":
		play.tick()
	play.way = AcrePlaythrough.Way.STILL
	play.play_for(60.0)
	assert_eq(play.state.flag(&"step"), &"house", "the house is still to be searched")
	assert_eq(play.lines_said, [&"too_far"] as Array[StringName])
	play.way = AcrePlaythrough.Way.NOTE_FIRST
	_assert_ends(play, "note first")
	assert_eq(play.steps_seen, STEP_ORDER)
	assert_eq(play.lines_dropped, [] as Array[StringName])
	assert_eq(play.lines_said, LINES)
	assert_eq(play.state.flag(&"coat"), &"seen")


## Pask answers what she said about the coats, and nothing else.
func test_the_coat_seen_before_the_hooks_still_has_its_question_and_its_answer() -> void:
	var play: AcrePlaythrough = _play(AcrePlaythrough.Way.COAT_FIRST)
	play.play_to(&"house")
	while play.state.flag(&"coat") != &"seen":
		play.tick()
	assert_eq(play.state.flag(&"step"), &"house")
	_assert_ends(play, "coat first")
	assert_eq(play.steps_seen, STEP_ORDER)
	assert_eq(play.lines_said, LINES)
	assert_gte(play.line_times[&"one_of_them"] - play.line_times[&"coats_gone"], 5.0 + 12.0)


## With the note read, the marks end as soon as Pask's answer about the coat is
## due, so that it comes ahead of the note; whether there is quiet for it or not.
func test_the_marks_end_with_the_note_and_the_answer_still_goes_first() -> void:
	var play: AcrePlaythrough = _play(AcrePlaythrough.Way.NOTE_FIRST)
	play.play_to(&"marks")
	play.is_restless = true
	assert_true(play.play_to(&"note", 31.0), "though it is never quiet")
	assert_almost_eq(play.step_times[&"note"] - play.step_times[&"marks"], ANSWER_DUE, 0.2)
	play.play_for(20.0)
	assert_eq(play.lines_said.back(), &"coats_gone")
	play.is_restless = false
	_assert_ends(play, "after a long fight")
	assert_eq(play.lines_said, LINES)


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
	assert_almost_eq(play.step_times[&"wind"] - play.step_times[&"note"], 150.0, 0.5)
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
	assert_eq(play.orders.back(), NOISE)
	assert_almost_eq(float(play.state.get_value(&"cue.noise_hint.at"))
		- play.step_times[&"tile_yard"], 30.0, 0.3)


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
	assert_eq(yard.objective_text(play.state), NOISE)
	play.state.apply({&"tin": &"rung"})
	assert_eq(yard.objective_text(play.state), yard.objective)


func test_no_noise_hint_for_those_who_have_rung_the_tin() -> void:
	var play: AcrePlaythrough = _play()
	play.play_to(&"tile_yard")
	play.state.apply({&"tin": &"rung"})
	play.hesitates = 120.0
	play.play_to(&"marks")
	assert_ne(play.state.flag(&"cue.noise_hint"), StoryCue.FIRED)


## There is nobody left to lure.
func test_no_noise_hint_once_no_animal_is_left() -> void:
	for ends: Array in [[&"killed", &"killed", &"killed"], [&"home", &"killed", &"home"]]:
		var play: AcrePlaythrough = _in_the_yard(ends)
		play.play_for(120.0)
		assert_ne(play.state.flag(&"cue.noise_hint"), StoryCue.FIRED, str(ends))
		assert_eq(play.orders.back(), "See what lies in the yard.")
		play.hesitates = 0.0
		_assert_ends(play, str(ends))


func test_the_noise_hint_goes_with_the_last_animal_and_comes_back_with_it() -> void:
	var play: AcrePlaythrough = _in_the_yard([&"killed", &"home", &"met"])
	play.play_for(40.0)
	assert_eq(play.orders.back(), NOISE, "one is left")
	play.state.apply({&"fetcher.9": &"home"})
	play.play_for(1.0)
	assert_eq(play.orders.back(), "See what lies in the yard.")
	play.state.apply({&"fetcher.9": &"met"})
	play.play_for(1.0)
	assert_eq(play.orders.back(), NOISE, "as when everybody fell")


## Someone who does not find the coat, with the farm's animals so.
func _in_the_yard(animals: Array) -> AcrePlaythrough:
	var play: AcrePlaythrough = _play()
	play.play_to(&"tile_yard")
	play.hesitates = 1000.0
	for index: int in ANIMALS.size():
		play.state.apply({ANIMALS[index]: animals[index]})
	return play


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
	play.at = play.chapter.places.at[&"coat"]
	play.play_to(&"marks")
	play.play_to(&"wind")
	var over: float = play.line_times[&"coats_gone"] + 5.0
	assert_gte(play.line_times[&"one_of_them"], over + 12.0)
	assert_eq(play.lines_said, LINES)
