extends GutTest
## StepRunner on a small made-up chapter of two steps and two cues.

var _chapter: ChapterData
var _state: StoryState
var _facts: StoryFacts


func before_each() -> void:
	_state = StoryState.new_story(&"small")
	_facts = StoryFacts.new()
	_facts.now = 100.0
	_chapter = ChapterData.new()
	_chapter.id = &"small"
	var first: StoryStep = _make_step(&"first", &"second")
	first.enter_changes = {&"vent.two": &"open"}
	first.enter_lines = [_cued(&"hello")]
	first.done = _flag_is(&"vent.two", &"lidded")
	var second: StoryStep = _make_step(&"second", &"")
	second.enter_changes = {&"peg": &"down"}
	_chapter.steps = [first, second]
	var clang: StoryCue = StoryCue.new()
	clang.id = &"clang"
	clang.condition = _flag_is(&"vent.two", &"set")
	clang.lines = [_cued(&"heard")]
	clang.changes = {&"crew.fallen": 7}
	var pack: StoryCue = StoryCue.new()
	pack.id = &"pack"
	pack.condition = _flag_is(&"vent.two", &"set")
	pack.once = false
	_chapter.cues = [clang, pack]


func _make_step(id: StringName, next: StringName) -> StoryStep:
	var step: StoryStep = StoryStep.new()
	step.id = id
	step.next = next
	return step


func _flag_is(key: StringName, value: StringName) -> StoryCondition:
	var condition: StoryCondition = StoryCondition.new()
	condition.key = key
	condition.value = value
	return condition


func _cued(line: StringName) -> StoryCuedLine:
	var cued: StoryCuedLine = StoryCuedLine.new()
	cued.line = line
	return cued


## One turn, applied.
func _turn() -> Dictionary:
	var changes: Dictionary = StepRunner.advance(_chapter, _state, _facts)
	_state.apply(changes)
	return changes


func _line_ids(changes: Dictionary) -> Array[StringName]:
	var ids: Array[StringName] = []
	for cued: StoryCuedLine in StepRunner.lines_for(_chapter, changes):
		ids.append(cued.line)
	return ids


func test_a_new_story_enters_the_first_step_once() -> void:
	var changes: Dictionary = _turn()
	assert_eq(changes[&"step"], &"first")
	assert_eq(changes[&"vent.two"], &"open", "what the step changes")
	assert_eq(_line_ids(changes), [&"hello"] as Array[StringName])
	assert_eq(_turn(), {}, "nothing more until something happens")


func test_a_story_made_with_its_first_step_still_enters_it() -> void:
	_state.apply({&"step": &"first"})
	assert_eq(_line_ids(_turn()), [&"hello"] as Array[StringName])


func test_an_unknown_step_starts_the_chapter() -> void:
	_state.apply({&"step": &"gone", &"step.entered": &"gone"})
	assert_eq(_turn()[&"step"], &"first")


func test_an_empty_chapter_changes_nothing() -> void:
	assert_eq(StepRunner.advance(ChapterData.new(), _state, _facts), {})


func test_a_finished_step_gives_way_to_the_next_and_the_last_stays() -> void:
	_turn()
	_state.apply({&"vent.two": &"lidded"})
	_facts.now = 130.0
	var changes: Dictionary = _turn()
	assert_eq(changes[&"step"], &"second")
	assert_eq(changes[&"peg"], &"down")
	assert_eq(StepRunner.step_seconds(_state, 134.0), 4.0)
	assert_eq(_turn(), {}, "the last step has no end")


func test_a_cue_fires_once_with_its_changes_and_lines() -> void:
	_turn()
	_state.apply({&"vent.two": &"set"})
	var changes: Dictionary = _turn()
	assert_eq(changes[&"cue.clang"], &"fired")
	assert_eq(changes[&"cue.clang.at"], 100.0)
	assert_eq(changes[&"crew.fallen"], 7)
	assert_eq(_line_ids(changes), [&"heard"] as Array[StringName])
	assert_eq(_turn(), {})


func test_only_a_repeating_cue_fires_again_when_a_lid_is_set_again() -> void:
	_turn()
	_state.apply({&"vent.two": &"set"})
	_turn()
	_state.apply({&"vent.two": &"open"})
	assert_eq(_turn(), {&"cue.pack": &"ready"})
	assert_eq(_turn(), {})
	_state.apply({&"vent.two": &"set"})
	var changes: Dictionary = _turn()
	assert_eq(changes[&"cue.pack"], &"fired")
	assert_does_not_have(changes, &"cue.clang")
	assert_eq(_line_ids(changes), [] as Array[StringName])


func test_a_line_waits_in_the_state_until_it_is_said() -> void:
	_turn()
	_state.apply({&"vent.two": &"set"})
	_turn()
	assert_eq(_line_ids(_state.values), [&"heard", &"hello"] as Array[StringName])
	_state.apply(StoryLine.said(&"hello"))
	assert_eq(_line_ids(_state.values), [&"heard"] as Array[StringName],
		"what whoever carries on still has to say")
	assert_eq(_line_ids(StepRunner.advance(_chapter, _state, _facts)),
		[] as Array[StringName], "but it is called for once")


func test_a_step_is_new_only_as_it_begins() -> void:
	_turn()
	assert_true(StepRunner.is_step_new(_state, 100.0, 3.0))
	assert_true(StepRunner.is_step_new(_state, 103.0, 3.0))
	assert_true(StepRunner.is_step_new(_state, 99.9, 3.0), "a guest's clock is a guess")
	assert_false(StepRunner.is_step_new(_state, 103.1, 3.0), "told late")
	assert_false(StepRunner.is_step_new(_state, 5.0, 3.0), "another clock")
	_state.forget_moments()
	assert_false(StepRunner.is_step_new(_state, 100.0, 3.0), "nobody knows when")


## What a guest who joins is told: every flag at once, however old.
func test_a_cue_told_late_is_not_new() -> void:
	_turn()
	assert_false(StoryCue.is_new(_state, &"clang", 100.0, 3.0), "not fired")
	_state.apply({&"vent.two": &"set"})
	_turn()
	assert_true(StoryCue.is_new(_state, &"clang", 100.0, 3.0))
	assert_true(StoryCue.is_new(_state, &"clang", 99.9, 3.0), "a guest's clock is a guess")
	assert_true(StoryCue.is_new(_state, &"clang", 103.0, 3.0))
	assert_false(StoryCue.is_new(_state, &"clang", 103.1, 3.0))
	_state.apply({&"vent.two": &"open"})
	_turn()
	assert_false(StoryCue.is_new(_state, &"pack", 100.0, 3.0), "ready again")
	_state.forget_moments()
	assert_false(StoryCue.is_new(_state, &"clang", 100.0, 3.0), "nobody knows when")


func test_forgotten_moments_start_again_from_now() -> void:
	_turn()
	_state.apply({&"vent.two": &"set"})
	_turn()
	_state.forget_moments()
	_facts.now = 3.0
	assert_eq(StepRunner.step_seconds(_state, 3.0), 0.0)
	assert_eq(_turn(), {
		&"step.at": 3.0, &"cue.clang.at": 3.0, &"cue.pack.at": 3.0})
	assert_eq(_turn(), {})


func test_a_moment_still_to_come_starts_again_from_now() -> void:
	_turn()
	_facts.now = 3.0
	assert_eq(_turn(), {&"step.at": 3.0}, "kept from an older, later clock")


func test_a_later_order_takes_the_place_of_the_first() -> void:
	var step: StoryStep = _chapter.steps[0]
	step.objective = "Take a lid."
	step.target = &"vent.two"
	var later: StoryObjective = StoryObjective.new()
	later.when = _flag_is(&"vent.two", &"set")
	later.text = "Pack it."
	step.later_objectives = [later]
	assert_eq(step.objective_text(_state), "Take a lid.")
	assert_eq(step.objective_target(_state), &"vent.two")
	_state.apply({&"vent.two": &"set"})
	assert_eq(step.objective_text(_state), "Pack it.")
	assert_eq(step.objective_target(_state), &"")
