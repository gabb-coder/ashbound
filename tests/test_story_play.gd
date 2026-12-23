extends GutTest
## Chapter 1 played through without the game (StoryPlaythrough): every step
## can be reached and finished, whatever the crew does and whoever leaves.

const CHAPTER_PATH: String = "res://src/story/content/ch1/chapter.tres"
const STEP_ORDER: Array[StringName] = [
	&"walk_in", &"lid_two", &"lid_five", &"lid_six", &"peg", &"end_card",
]

var _chapter: ChapterData = load(CHAPTER_PATH)


func _play() -> StoryPlaythrough:
	return StoryPlaythrough.new(_chapter, StoryState.new_story(&"ch1"))


func test_played_through_from_start_to_end_card() -> void:
	var play: StoryPlaythrough = _play()
	assert_true(play.play_to(&"end_card"), "stopped at %s" % play.state.flag(&"step"))
	assert_eq(play.steps_seen, STEP_ORDER)
	assert_eq(play.lines_said.size(), _chapter.lines.size(), "%s" % [play.lines_said])
	for cue: StoryCue in _chapter.cues:
		assert_eq(play.times_called.get(StoryCue.flag_key(cue.id), 0), 1, cue.id)


func test_pask_speaks_of_vent_two_before_its_fight_and_warns_during_it() -> void:
	var play: StoryPlaythrough = _play()
	play.play_to(&"lid_five")
	var rung_at: float = play.state.get_value(&"cue.clang.at")
	assert_lt(play.line_times[&"start_with_two"], rung_at)
	assert_between(play.line_times[&"heard_that"] - rung_at, 2.0, 3.0)
	assert_lt(play.line_times[&"let_them_go"], play.step_times[&"lid_five"])


func test_the_grave_comes_after_the_glow_and_before_the_next_job() -> void:
	var play: StoryPlaythrough = _play()
	play.play_to(&"lid_six")
	var sealed_at: float = play.state.get_value(&"cue.grave.at")
	assert_gt(play.line_times[&"they_built_down"], sealed_at + 5.5)
	assert_eq(play.lines_said.slice(-4), [
		&"yard_is_a_roof", &"they_built_down", &"then_it_burned",
		&"closing_a_grave"] as Array[StringName])


func test_vent_six_waits_for_the_pack_still_on_its_way() -> void:
	var play: StoryPlaythrough = _play()
	play.play_to(&"peg")
	var called_at: float = play.state.get_value(&"cue.pack_six.at")
	assert_gt(play.step_times[&"peg"], called_at
		+ StoryPlaythrough.SECOND_PACK_DELAY + StoryPlaythrough.FIGHT_SECONDS)


func test_peg_stays_down_six_seconds_and_pask_is_heard() -> void:
	var play: StoryPlaythrough = _play()
	play.play_to(&"end_card")
	var down_at: float = play.state.get_value(&"cue.peg_stays_down.at")
	assert_between(play.step_times[&"end_card"] - down_at, 6.0, 8.0)
	assert_eq(play.lines_said.back(), &"good_reading")


func test_killing_every_animal_still_ends_the_chapter() -> void:
	var play: StoryPlaythrough = _play()
	play.animals_turn = false
	assert_true(play.play_to(&"end_card"))
	assert_does_not_have(play.lines_said, &"let_them_go")


func test_peg_falls_unseen_after_thirty_seconds() -> void:
	var play: StoryPlaythrough = _play()
	play.is_peg_watched = false
	assert_true(play.play_to(&"end_card"))
	assert_almost_eq(
		float(play.state.get_value(&"cue.peg_falls.at")) - play.step_times[&"peg"],
		30.0, 0.5)


func test_a_peg_that_never_settles_does_not_hold_the_chapter_up() -> void:
	var play: StoryPlaythrough = _play()
	play.peg_works = false
	assert_true(play.play_to(&"end_card"))
	assert_eq(play.state.flag(&"peg"), &"down", "she is down all the same")


func test_an_early_knock_does_not_end_the_chapter() -> void:
	var play: StoryPlaythrough = _play()
	play.play_to(&"lid_two")
	play.state.apply({&"peg": &"down"})
	play.play_for(1.0)
	assert_ne(play.state.flag(&"cue.peg_stays_down"), StoryCue.FIRED)


func test_every_step_can_be_started_from_and_finished() -> void:
	for index: int in STEP_ORDER.size() - 1:
		var state: StoryState = StoryState.new_story(&"ch1")
		state.apply({
			&"step": STEP_ORDER[index], &"vent.two": &"open",
			&"vent.five": &"open", &"vent.six": &"open", &"peg": &"up"})
		var play: StoryPlaythrough = StoryPlaythrough.new(_chapter, state)
		assert_true(play.play_to(STEP_ORDER[index + 1]), STEP_ORDER[index])


## In each step, at moments spread over it: a guest carries on from its copy
## with a clock that is behind the old one, or ahead of it.
func test_a_host_leaving_at_any_moment_leaves_a_chapter_that_ends() -> void:
	for step: StringName in STEP_ORDER.slice(0, -1):
		for wait: float in [0.0, 7.0, 16.0, 25.0, 40.0]:
			for clock: float in [2.0, 9000.0]:
				var play: StoryPlaythrough = _play()
				play.play_to(step)
				play.play_for(wait)
				play.change_host(clock)
				assert_true(play.play_to(&"end_card"),
					"%s, %d s in, clock %d" % [step, wait, clock])


func test_a_lid_set_again_brings_its_pack_again() -> void:
	var play: StoryPlaythrough = _play()
	play.play_to(&"lid_two")
	play.play_for(StoryPlaythrough.SET_SECONDS + 5.0)
	assert_eq(play.state.flag(&"vent.two"), &"set")
	play.change_host(2.0)
	play.play_to(&"lid_five")
	assert_eq(play.times_called[&"cue.pack_two"], 2)
	assert_eq(play.times_called[&"cue.clang"], 1, "Pask says it once")
