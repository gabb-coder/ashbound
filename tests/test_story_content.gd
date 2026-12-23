extends GutTest
## Chapter 1 as written: what it names exists, and what it shows is short
## and gives nothing away. test_story_play.gd plays it.

const CHAPTER_PATH: String = "res://src/story/content/ch1/chapter.tres"
const MAX_LINE_WORDS: int = 14
const MAX_OBJECTIVE_WORDS: int = 8
## The strip must stay up this long for each word, s.
const SECONDS_PER_WORD: float = 0.35
## Places the level gives a distance or a view of.
const PLACES: Array[StringName] = [
	&"sledge", &"peg", &"vent.two", &"vent.five", &"vent.six",
]
const VENT_STATES: Array[StringName] = [&"open", &"set", &"lidded"]
## Words Chapter 1 must not show: the animals' own names, and what Marrable
## calls them.
const HIDDEN_WORDS: Array[String] = [
	"captain", "juniper", "mrs pell", "pell", "biscuit", "old thursday",
	"thursday", "nettle", "dimity", "sexton", "plum", "bramble", "halfpenny",
	"goose", "tinker", "magpie", "ladle", "cobb", "dove", "ferry", "thimble",
	"old kit", "kit", "ransom", "tuppence", "moss", "bell", "fetcher",
	"fetchers",
]
const STEP_ORDER: Array[StringName] = [
	&"walk_in", &"lid_two", &"lid_five", &"lid_six", &"peg", &"end_card",
]

## Loaded, not preloaded: a preloaded constant's typed arrays do not match
## their own class when a script is parsed (Godot 4.4).
var _chapter: ChapterData = load(CHAPTER_PATH)


func _every_text() -> PackedStringArray:
	var texts: PackedStringArray = _chapter.end_card.duplicate()
	texts.append(_chapter.title)
	for line: StoryLine in _chapter.lines:
		texts.append(line.speaker)
		texts.append(line.text)
	for step: StoryStep in _chapter.steps:
		texts.append(step.objective)
		for later: StoryObjective in step.later_objectives:
			texts.append(later.text)
	return texts


func _cued_lines() -> Array[StoryCuedLine]:
	var found: Array[StoryCuedLine] = []
	for step: StoryStep in _chapter.steps:
		found.append_array(step.enter_lines)
	for cue: StoryCue in _chapter.cues:
		found.append_array(cue.lines)
	return found


func _cue_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for cue: StoryCue in _chapter.cues:
		ids.append(cue.id)
	return ids


func _with_parts(condition: StoryCondition) -> Array[StoryCondition]:
	var found: Array[StoryCondition] = [condition]
	for part: StoryCondition in condition.parts:
		found.append_array(_with_parts(part))
	return found


func test_ids_are_there_and_not_repeated() -> void:
	var ids: Array[StringName] = _cue_ids()
	for step: StoryStep in _chapter.steps:
		ids.append(step.id)
	for line: StoryLine in _chapter.lines:
		ids.append(line.id)
	assert_does_not_have(ids, &"")
	var seen: Dictionary = {}
	for id: StringName in ids:
		assert_does_not_have(seen, id, "%s is used twice" % id)
		seen[id] = true


func test_the_steps_are_the_plans_and_lead_to_one_another() -> void:
	var ids: Array[StringName] = []
	var step: StoryStep = _chapter.first_step()
	while step != null and ids.size() < STEP_ORDER.size():
		ids.append(step.id)
		assert_eq(step.done == null, step.next == &"", "%s's end" % step.id)
		step = _chapter.get_step(step.next)
	assert_eq(ids, STEP_ORDER)
	assert_eq(_chapter.steps.size(), STEP_ORDER.size())


func test_every_line_is_called_for_exactly_once() -> void:
	var called: Array[StringName] = []
	for cued: StoryCuedLine in _cued_lines():
		assert_not_null(_chapter.get_line(cued.line), "%s" % cued.line)
		assert_does_not_have(called, cued.line)
		called.append(cued.line)
	assert_eq(called.size(), _chapter.lines.size())
	assert_eq(_chapter.lines.size(), 10, "the plan's printed lines")


func test_conditions_ask_only_about_what_exists() -> void:
	var asked: Array[StoryCondition] = []
	for step: StoryStep in _chapter.steps:
		if step.done != null:
			asked.append_array(_with_parts(step.done))
	for cue: StoryCue in _chapter.cues:
		asked.append_array(_with_parts(cue.condition))
	for condition: StoryCondition in asked:
		match condition.kind:
			StoryCondition.Kind.NEAR, StoryCondition.Kind.IN_VIEW:
				assert_has(PLACES, condition.key)
			StoryCondition.Kind.CUE_SECONDS:
				assert_has(_cue_ids(), condition.key)
			StoryCondition.Kind.ALL_OF, StoryCondition.Kind.ANY_OF:
				assert_false(condition.parts.is_empty(), "joins nothing")
			StoryCondition.Kind.FLAG_IS:
				_check_flag(condition)


func _check_flag(condition: StoryCondition) -> void:
	var key: String = condition.key
	if key.begins_with("vent."):
		assert_has(PLACES, condition.key)
		assert_has(VENT_STATES, condition.value)
	elif key.begins_with("fetcher."):
		assert_between(key.trim_prefix("fetcher.").to_int(), 1, 6)
		assert_has([&"met", &"home", &"killed"], condition.value)
	elif key == "step":
		assert_has(STEP_ORDER, condition.value)
	else:
		assert_eq(key, "peg")
		assert_has([&"up", &"down"], condition.value)


func test_orders_are_short_and_need_only_the_state() -> void:
	for step: StoryStep in _chapter.steps:
		assert_eq(step.objective == "", step.id == &"end_card", step.id)
		_check_order(step.objective, step.target)
		_check_order(step.fetch_objective, step.target)
		assert_eq(step.fetch_objective != "", step.objective.contains("lid"), step.id)
		for later: StoryObjective in step.later_objectives:
			assert_ne(later.text, "")
			_check_order(later.text, later.target)
			for condition: StoryCondition in _with_parts(later.when):
				assert_eq(condition.kind, StoryCondition.Kind.FLAG_IS,
					"a guest knows no facts")


func _check_order(text: String, target: StringName) -> void:
	assert_true(text == "" or text.ends_with("."), text)
	assert_lte(text.split(" ", false).size(), MAX_OBJECTIVE_WORDS, text)
	assert_true(target == &"" or target in PLACES, "place %s" % target)


func test_lines_are_short_and_stay_long_enough_to_read() -> void:
	for line: StoryLine in _chapter.lines:
		var words: int = line.text.split(" ", false).size()
		assert_between(words, 1, MAX_LINE_WORDS, line.text)
		assert_gte(line.hold_seconds, words * SECONDS_PER_WORD, line.text)
		assert_eq(line.speaker, "PASK", line.id)


func test_only_the_lines_about_a_fight_print_during_one() -> void:
	var urgent: Array[StringName] = []
	for line: StoryLine in _chapter.lines:
		if line.urgent:
			urgent.append(line.id)
	assert_eq(urgent, [&"heard_that", &"let_them_go"] as Array[StringName])


func test_nothing_shown_names_an_animal() -> void:
	var words: RegEx = RegEx.create_from_string(
		"(?i)\\b(%s)\\b" % "|".join(HIDDEN_WORDS))
	assert_not_null(words.search("Mind Biscuit."), "the search itself works")
	for text: String in _every_text():
		assert_null(words.search(text), text)
