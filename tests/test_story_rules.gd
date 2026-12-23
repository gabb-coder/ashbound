extends GutTest
## Chapter 1's rules one at a time: just before each is met nothing happens,
## and just after it does. test_story_play.gd plays them together.

const CHAPTER_PATH: String = "res://src/story/content/ch1/chapter.tres"
const NOW: float = 1000.0
## The steps that end in a fight, and the cue that calls its pack.
const FIGHTS: Dictionary[StringName, StringName] = {
	&"lid_two": &"pack_two", &"lid_six": &"pack_six",
}

var _chapter: ChapterData = load(CHAPTER_PATH)
var _state: StoryState
var _facts: StoryFacts


## In the middle of `step`, with nothing done yet and nothing going on.
func _stand_in(step: StringName) -> void:
	_state = StoryState.new_story(&"ch1")
	_state.apply({
		&"step": step, &"step.entered": step, &"step.at": NOW - 1.0,
		&"vent.two": &"open", &"vent.five": &"open", &"vent.six": &"open",
		&"peg": &"up"})
	_facts = StoryFacts.new()
	_facts.now = NOW
	_facts.quiet_for = 100.0
	_facts.lines_idle = true


## The cue fired `ago` seconds before now.
func _set_fired(cue: StringName, ago: float) -> void:
	_state.apply({
		StoryCue.flag_key(cue): StoryCue.FIRED, StoryCue.moment_key(cue): NOW - ago})


func _turn() -> Dictionary:
	return StepRunner.advance(_chapter, _state, _facts)


func _fires(cue: StringName) -> bool:
	return _turn().get(StoryCue.flag_key(cue), &"") == StoryCue.FIRED


## The step that begins now, or an empty name.
func _next_step() -> StringName:
	return _turn().get(StepRunner.STEP, &"")


func test_the_chapter_begins_with_everything_undone() -> void:
	_state = StoryState.new_story(&"ch1")
	_state.apply({
		&"vent.two": &"lidded", &"vent.two.packed": 1.0, &"vent.five": &"lidded",
		&"vent.five.packed": 1.0, &"vent.six": &"set", &"vent.six.packed": 0.5,
		&"peg": &"down"})
	_facts = StoryFacts.new()
	_state.apply(_turn())
	for vent: StringName in [&"vent.two", &"vent.five", &"vent.six"]:
		assert_eq(_state.flag(vent), &"open")
		assert_eq(_state.get_value(StringName("%s.packed" % vent)), 0.0)
	assert_eq(_state.flag(&"peg"), &"up")
	assert_eq(_chapter.first_step().objective_target(_state), &"sledge")


func test_the_walk_in_ends_fifteen_metres_from_the_sledge() -> void:
	_stand_in(&"walk_in")
	assert_eq(_next_step(), &"", "nobody is there")
	_facts.near = {&"sledge": 15.1}
	assert_eq(_next_step(), &"")
	_facts.near = {&"sledge": 15.0}
	assert_eq(_next_step(), &"lid_two")


func test_the_howls_come_on_the_way_in_one_after_the_other() -> void:
	_stand_in(&"walk_in")
	_facts.near = {&"sledge": 74.1}
	assert_false(_fires(&"howl_ahead"), "they have hardly set off")
	_facts.near = {&"sledge": 74.0}
	assert_true(_fires(&"howl_ahead"))
	_set_fired(&"howl_ahead", 4.9)
	assert_false(_fires(&"howl_behind"))
	_set_fired(&"howl_ahead", 5.0)
	assert_true(_fires(&"howl_behind"))
	_state.apply({&"step": &"lid_two", &"step.entered": &"lid_two"})
	assert_false(_fires(&"howl_behind"), "only while walking in")
	_state.apply({&"cue.howl_ahead": &""})
	assert_false(_fires(&"howl_ahead"), "only while walking in")


func test_what_a_lid_sets_off_comes_as_it_is_set_not_when_it_is_sealed() -> void:
	var cues: Dictionary[StringName, StringName] = {
		&"clang": &"vent.two", &"pack_two": &"vent.two", &"stone": &"vent.five",
		&"pack_six": &"vent.six"}
	for cue: StringName in cues:
		_stand_in(&"lid_two")
		assert_false(_fires(cue), "%s with no lid on" % cue)
		_state.apply({cues[cue]: &"set"})
		assert_true(_fires(cue), "%s with the lid set" % cue)
		_state.apply({cues[cue]: &"lidded"})
		assert_true(_fires(cue), "%s never heard of it being set" % cue)


func test_the_grave_waits_for_the_seal() -> void:
	_stand_in(&"lid_five")
	_state.apply({&"vent.five": &"set"})
	assert_false(_fires(&"grave"))
	_state.apply({&"vent.five": &"lidded"})
	assert_true(_fires(&"grave"))


func test_a_lid_set_again_calls_its_pack_again() -> void:
	for step: StringName in FIGHTS:
		var vent: StringName = _chapter.get_step(step).target
		_stand_in(step)
		_state.apply({vent: &"set"})
		_state.apply(_turn())
		_state.apply({vent: &"open"})
		_state.apply(_turn())
		_state.apply({vent: &"set"})
		assert_true(_fires(FIGHTS[step]), FIGHTS[step])


## Each part of the plan's rule, missing alone, holds the step.
func test_a_fight_is_over_only_when_sealed_called_arrived_and_quiet() -> void:
	for step: StringName in FIGHTS:
		var next: StringName = _chapter.get_step(step).next
		_end_fight(step)
		assert_eq(_next_step(), next, "all of it done")
		_end_fight(step)
		_state.apply({_chapter.get_step(step).target: &"set"})
		assert_eq(_next_step(), &"", "%s not sealed" % step)
		_end_fight(step)
		_state.apply({StoryCue.flag_key(FIGHTS[step]): StoryCue.READY})
		assert_eq(_next_step(), &"", "%s's pack not called" % step)
		_end_fight(step)
		_facts.packs_waiting = 1
		assert_eq(_next_step(), &"", "%s's pack on its way" % step)
		_end_fight(step)
		_facts.quiet_for = 1.9
		assert_eq(_next_step(), &"", "%s not quiet for long enough" % step)


func _end_fight(step: StringName) -> void:
	_stand_in(step)
	_state.apply({_chapter.get_step(step).target: &"lidded"})
	_set_fired(FIGHTS[step], 60.0)
	_facts.quiet_for = 2.0


func test_vent_five_is_over_once_the_glow_has_died_and_pask_has_spoken() -> void:
	_stand_in(&"lid_five")
	_state.apply({&"vent.five": &"lidded"})
	_set_fired(&"grave", 5.9)
	assert_eq(_next_step(), &"", "still glowing")
	_set_fired(&"grave", 6.0)
	assert_eq(_next_step(), &"lid_six")
	_state.apply({&"vent.five": &"set"})
	assert_eq(_next_step(), &"", "not sealed")
	_state.apply({&"vent.five": &"lidded"})
	_facts.lines_idle = false
	_set_fired(&"grave", 59.9)
	assert_eq(_next_step(), &"", "he is still talking")
	_set_fired(&"grave", 60.0)
	assert_eq(_next_step(), &"lid_six", "not for ever")


func test_peg_falls_when_watched_in_quiet_or_after_thirty_seconds() -> void:
	_stand_in(&"peg")
	_facts.in_view = {&"peg": true}
	_facts.quiet_for = 4.9
	assert_false(_fires(&"peg_falls"), "hardly quiet yet")
	_facts.quiet_for = 5.0
	assert_true(_fires(&"peg_falls"))
	_facts.in_view = {}
	_facts.step_seconds = 29.9
	assert_false(_fires(&"peg_falls"), "nobody sees her")
	_facts.step_seconds = 30.0
	assert_true(_fires(&"peg_falls"))
	_state.apply({&"step": &"lid_six", &"step.entered": &"lid_six"})
	assert_false(_fires(&"peg_falls"), "not before her step")


func test_peg_stays_down_only_once_she_is_down() -> void:
	_stand_in(&"peg")
	_set_fired(&"peg_falls", 1.0)
	assert_false(_fires(&"peg_stays_down"), "she gets up again")
	_state.apply({&"peg": &"down"})
	assert_true(_fires(&"peg_stays_down"))


func test_the_chapter_ends_after_pegs_last_fall() -> void:
	_stand_in(&"peg")
	_set_fired(&"peg_falls", 39.9)
	_set_fired(&"peg_stays_down", 5.9)
	assert_eq(_next_step(), &"")
	_set_fired(&"peg_stays_down", 6.0)
	assert_eq(_next_step(), &"end_card")
	_state.apply({&"cue.peg_stays_down": &""})
	assert_eq(_next_step(), &"", "she may settle yet")
	_set_fired(&"peg_falls", 40.0)
	assert_eq(_next_step(), &"end_card", "she never settled")


## Nobody can fight or read behind the end card.
func test_the_end_card_waits_for_quiet_and_for_pask_but_not_for_ever() -> void:
	_stand_in(&"peg")
	_set_fired(&"peg_falls", 119.9)
	_set_fired(&"peg_stays_down", 100.0)
	_facts.quiet_for = 1.9
	assert_eq(_next_step(), &"", "a fight")
	_facts.quiet_for = 2.0
	assert_eq(_next_step(), &"end_card")
	_facts.lines_idle = false
	assert_eq(_next_step(), &"", "Pask is still talking")
	_facts.quiet_for = 0.0
	_set_fired(&"peg_falls", 120.0)
	assert_eq(_next_step(), &"end_card", "not for ever")


func test_any_animal_that_goes_home_brings_the_line_about_it() -> void:
	for number: int in range(1, 7):
		_stand_in(&"lid_two")
		assert_false(_fires(&"first_turn"))
		_state.apply({StringName("fetcher.%d" % number): &"killed"})
		assert_false(_fires(&"first_turn"), "a dead one goes nowhere")
		_state.apply({StringName("fetcher.%d" % number): &"home"})
		assert_true(_fires(&"first_turn"), "number %d" % number)


## What the crew is told, and where it is sent, as the vent of the step
## goes from open to set to sealed.
func test_each_order_is_about_the_vent_of_its_own_step() -> void:
	var vents: Dictionary[StringName, StringName] = {
		&"lid_two": &"vent.two", &"lid_five": &"vent.five", &"lid_six": &"vent.six"}
	for id: StringName in vents:
		_stand_in(id)
		var step: StoryStep = _chapter.get_step(id)
		assert_true(step.needs_fetching(_state, false), id)
		assert_false(step.needs_fetching(_state, true), "somebody has one")
		assert_string_starts_with(step.fetch_objective, "Fetch a lid for Vent ")
		assert_string_ends_with(step.fetch_objective.to_lower(),
			" %s." % String(vents[id]).trim_prefix("vent."))
		assert_string_starts_with(step.objective_text(_state), "Take the lid to Vent ")
		assert_string_ends_with(step.objective_text(_state).to_lower(),
			" %s." % String(vents[id]).trim_prefix("vent."))
		assert_eq(step.objective_target(_state), vents[id])
		_state.apply({vents[id]: &"set"})
		assert_string_contains(step.objective_text(_state), "clay", id)
		assert_false(step.needs_fetching(_state, false), "it lies on %s" % id)
		assert_eq(step.objective_target(_state), vents[id], "to pack %s" % id)
		_state.apply({vents[id]: &"lidded"})
		assert_false(step.objective_text(_state).contains("clay"), id)
		assert_has([vents[id], &""], step.objective_target(_state), "after %s" % id)
