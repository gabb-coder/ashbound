extends GutTest
## StoryCondition: each kind just short of being met and just met.

var _state: StoryState
var _facts: StoryFacts


func before_each() -> void:
	_state = StoryState.new()
	_facts = StoryFacts.new()


func _make(
	kind: StoryCondition.Kind, key: StringName = &"", amount: float = 0.0,
	value: StringName = &"",
) -> StoryCondition:
	var condition: StoryCondition = StoryCondition.new()
	condition.kind = kind
	condition.key = key
	condition.amount = amount
	condition.value = value
	return condition


func _is_met(condition: StoryCondition) -> bool:
	return condition.is_met(_state, _facts)


func test_a_flag_must_be_the_value_asked_for() -> void:
	var condition: StoryCondition = _make(
		StoryCondition.Kind.FLAG_IS, &"vent.two", 0.0, &"lidded")
	assert_false(_is_met(condition), "never stored")
	_state.apply({&"vent.two": &"set"})
	assert_false(_is_met(condition), "another value")
	_state.apply({&"vent.two": &"lidded"})
	assert_true(_is_met(condition))


func test_a_count_must_reach_the_amount() -> void:
	var condition: StoryCondition = _make(
		StoryCondition.Kind.COUNT_AT_LEAST, &"crew.fallen", 2.0)
	assert_false(_is_met(condition), "never stored")
	_state.apply({&"crew.fallen": 1})
	assert_false(_is_met(condition))
	_state.apply({&"crew.fallen": 2})
	assert_true(_is_met(condition))


func test_near_measures_to_the_named_place() -> void:
	var condition: StoryCondition = _make(StoryCondition.Kind.NEAR, &"sledge", 15.0)
	assert_false(_is_met(condition), "no player known")
	_facts.near = {&"peg": 1.0, &"sledge": 15.1}
	assert_false(_is_met(condition))
	_facts.near[&"sledge"] = 15.0
	assert_true(_is_met(condition))


func test_in_view_asks_about_the_named_place() -> void:
	var condition: StoryCondition = _make(StoryCondition.Kind.IN_VIEW, &"peg")
	_facts.in_view = {&"tam": true}
	assert_false(_is_met(condition))
	_facts.in_view[&"peg"] = true
	assert_true(_is_met(condition))


func test_seen_from_is_how_near_the_one_who_looks_is() -> void:
	var condition: StoryCondition = _make(StoryCondition.Kind.SEEN_FROM, &"hooks", 3.5)
	_facts.near = {&"hooks": 1.0}
	_facts.in_view = {&"hooks": true}
	assert_false(_is_met(condition), "somebody near, and somebody looking")
	_facts.seen_from = {&"hooks": 3.6}
	assert_false(_is_met(condition))
	_facts.seen_from[&"hooks"] = 3.5
	assert_true(_is_met(condition))


func test_a_flag_must_not_be_the_value_named() -> void:
	var condition: StoryCondition = _make(
		StoryCondition.Kind.FLAG_IS_NOT, &"fetcher.7", 0.0, &"killed")
	assert_true(_is_met(condition), "never stored")
	_state.apply({&"fetcher.7": &"met"})
	assert_true(_is_met(condition))
	_state.apply({&"fetcher.7": &"killed"})
	assert_false(_is_met(condition))


func test_times_must_have_passed() -> void:
	var quiet: StoryCondition = _make(StoryCondition.Kind.QUIET_FOR, &"", 5.0)
	var lasted: StoryCondition = _make(StoryCondition.Kind.STEP_SECONDS, &"", 30.0)
	_facts.quiet_for = 4.9
	_facts.step_seconds = 29.9
	assert_false(_is_met(quiet))
	assert_false(_is_met(lasted))
	_facts.quiet_for = 5.0
	assert_true(_is_met(quiet))
	assert_false(_is_met(lasted), "quiet is not the step's time")
	_facts.step_seconds = 30.0
	assert_true(_is_met(lasted))


func test_lines_and_packs() -> void:
	var said: StoryCondition = _make(StoryCondition.Kind.LINES_DONE)
	var arrived: StoryCondition = _make(StoryCondition.Kind.NO_PACK_WAITING)
	assert_false(_is_met(said))
	assert_true(_is_met(arrived))
	_facts.lines_idle = true
	_facts.packs_waiting = 1
	assert_true(_is_met(said))
	assert_false(_is_met(arrived))


func test_joined_conditions() -> void:
	var all: StoryCondition = _make(StoryCondition.Kind.ALL_OF)
	var any: StoryCondition = _make(StoryCondition.Kind.ANY_OF)
	assert_false(_is_met(all), "nothing asked is not met")
	assert_false(_is_met(any), "nothing asked is not met")
	var parts: Array[Resource] = [
		_make(StoryCondition.Kind.LINES_DONE),
		_make(StoryCondition.Kind.IN_VIEW, &"peg"),
	]
	all.parts = parts
	any.parts = parts
	assert_false(_is_met(any))
	_facts.in_view = {&"peg": true}
	assert_true(_is_met(any), "one of two")
	assert_false(_is_met(all), "one of two")
	_facts.lines_idle = true
	assert_true(_is_met(all))


func test_a_cues_age_counts_only_once_it_has_fired() -> void:
	var condition: StoryCondition = _make(
		StoryCondition.Kind.CUE_SECONDS, &"stone", 6.0)
	_facts.now = 100.0
	_state.apply({&"cue.stone": &"ready", &"cue.stone.at": 10.0})
	assert_false(_is_met(condition), "ready again")
	_state.apply({&"cue.stone": &"fired", &"cue.stone.at": 94.1})
	assert_false(_is_met(condition))
	_facts.now = 100.2
	assert_true(_is_met(condition))
	_state.forget_moments()
	assert_false(_is_met(condition), "its moment was forgotten")


func test_everyone_is_far_only_when_the_nearest_is() -> void:
	var condition: StoryCondition = _make(StoryCondition.Kind.ALL_FAR, &"farm", 130.0)
	assert_false(_is_met(condition), "nobody lives, or there is no such place")
	_facts.near[&"farm"] = 130.0
	assert_false(_is_met(condition))
	_facts.near[&"farm"] = 130.1
	assert_true(_is_met(condition))
