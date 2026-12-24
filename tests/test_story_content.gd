extends GutTest
## Every chapter as written: what it names exists, and what it shows is
## short and gives nothing away. test_story_play.gd and
## test_story_play_acre.gd play them.

const CHAPTERS: Array[StringName] = [&"ch1", &"ch2"]
const MAX_LINE_WORDS: int = 14
const MAX_OBJECTIVE_WORDS: int = 8
## The strip must stay up this long for each word, s.
const SECONDS_PER_WORD: float = 0.35
## Places the yard gives a distance or a view of; a chapter played further
## away has its own (ChapterPlaces).
const YARD_PLACES: Array[StringName] = [
	&"sledge", &"peg", &"vent.two", &"vent.five", &"vent.six",
]
## The animals' own names, and what Marrable calls them: nobody has told the
## crew any of them yet.
const ANIMAL_NAMES: Array[String] = [
	"juniper", "mrs pell", "pell", "biscuit", "old thursday",
	"thursday", "nettle", "dimity", "sexton", "plum", "bramble", "halfpenny",
	"goose", "tinker", "magpie", "ladle", "cobb", "dove", "ferry", "thimble",
	"old kit", "kit", "ransom", "tuppence", "moss", "fetcher", "fetchers",
]
## And what each chapter keeps to itself besides.
const HIDDEN_BESIDES: Dictionary[StringName, Array] = {
	&"ch1": ["captain", "bell"], &"ch2": ["bell"],
}
const STEP_ORDER: Dictionary[StringName, Array] = {
	&"ch1": [&"walk_in", &"lid_two", &"lid_five", &"lid_six", &"peg", &"end_card"],
	&"ch2": [
		&"walk_out", &"fallen_man", &"uphill", &"house", &"tile_yard", &"marks", &"note",
		&"wind", &"end_card",
	],
}
const LINE_COUNT: Dictionary[StringName, int] = {&"ch1": 10, &"ch2": 7}
const URGENT: Dictionary[StringName, Array] = {
	&"ch1": [&"heard_that", &"let_them_go"], &"ch2": [],
}
const SPEAKERS: Dictionary[StringName, Array] = {
	&"ch1": ["PASK"], &"ch2": ["PASK", "NOTE"],
}

## Loaded, not preloaded: a preloaded constant's typed arrays do not match
## their own class when a script is parsed (Godot 4.4).
var _chapter: ChapterData


func _each_chapter(check: Callable) -> void:
	for id: StringName in CHAPTERS:
		_chapter = ChapterData.named(id)
		assert_not_null(_chapter, id)
		check.call()


func _places() -> Array[StringName]:
	return _chapter.places.at.keys() if _chapter.id != &"ch1" else YARD_PLACES


func _every_text() -> PackedStringArray:
	var texts: PackedStringArray = _chapter.end_card.duplicate()
	texts.append_array(_chapter.opening)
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


## The state keeps cues and lines of every chapter side by side, and guests
## are told of steps by name. Only the last step is called the same everywhere.
func test_ids_are_there_and_not_repeated_in_the_whole_story() -> void:
	var seen: Dictionary = {}
	_each_chapter(func() -> void:
		var ids: Array[String] = []
		for cue: StoryCue in _chapter.cues:
			ids.append(StoryCue.flag_key(cue.id))
		for step: StoryStep in _chapter.steps:
			if step.id != &"end_card":
				ids.append("step.%s" % step.id)
		for line: StoryLine in _chapter.lines:
			ids.append(StoryLine.flag_key(line.id))
		for id: String in ids:
			assert_false(id.ends_with("."), "one has no name")
			assert_does_not_have(seen, id, "%s is used twice" % id)
			seen[id] = true)


func test_the_steps_are_the_plans_and_lead_to_one_another() -> void:
	_each_chapter(func() -> void:
		var order: Array = STEP_ORDER[_chapter.id]
		var ids: Array = []
		var step: StoryStep = _chapter.first_step()
		assert_eq(step.id, StoryState.FIRST_STEPS[_chapter.id])
		while step != null and ids.size() < order.size():
			ids.append(step.id)
			assert_eq(step.done == null, step.next == &"", "%s's end" % step.id)
			step = _chapter.get_step(step.next)
		assert_eq(ids, order)
		assert_eq(_chapter.steps.size(), order.size())
		assert_not_null(_chapter.get_step(_chapter.title_step), "where its title is shown"))


func test_every_line_is_called_for_exactly_once() -> void:
	_each_chapter(func() -> void:
		var called: Array[StringName] = []
		for cued: StoryCuedLine in _cued_lines():
			assert_not_null(_chapter.get_line(cued.line), "%s" % cued.line)
			assert_does_not_have(called, cued.line)
			called.append(cued.line)
			assert_true(cued.only_in == &"" or _chapter.get_step(cued.only_in) != null, cued.line)
		assert_eq(called.size(), _chapter.lines.size())
		assert_eq(_chapter.lines.size(), LINE_COUNT[_chapter.id], "the plan's printed lines"))


func test_conditions_ask_only_about_what_exists() -> void:
	_each_chapter(func() -> void:
		var asked: Array[StoryCondition] = []
		for step: StoryStep in _chapter.steps:
			if step.done != null:
				asked.append_array(_with_parts(step.done))
		for cue: StoryCue in _chapter.cues:
			asked.append_array(_with_parts(cue.condition))
		for condition: StoryCondition in asked:
			_check_condition(condition))


func _check_condition(condition: StoryCondition) -> void:
	match condition.kind:
		StoryCondition.Kind.NEAR, StoryCondition.Kind.IN_VIEW, StoryCondition.Kind.ALL_FAR, \
		StoryCondition.Kind.SEEN_FROM:
			assert_has(_places(), condition.key)
		StoryCondition.Kind.CUE_SECONDS:
			assert_has(_cue_ids(), condition.key)
		StoryCondition.Kind.ALL_OF, StoryCondition.Kind.ANY_OF:
			assert_false(condition.parts.is_empty(), "joins nothing")
		StoryCondition.Kind.FLAG_IS, StoryCondition.Kind.FLAG_IS_NOT:
			_check_flag(condition)


func _check_flag(condition: StoryCondition) -> void:
	var parts: PackedStringArray = String(condition.key).split(".")
	match parts[0]:
		"step":
			assert_has(STEP_ORDER[_chapter.id], condition.value)
		"cue":
			assert_has(_cue_ids(), StringName(parts[1]))
			assert_eq(condition.value, StoryCue.FIRED)
		"line":
			assert_not_null(_chapter.get_line(StringName(parts[1])), condition.key)
			assert_eq(condition.value, StoryLine.SAID)
		_:
			assert_has(StoryState.ALLOWED_NAMES[parts[0]], condition.value)
			assert_true(_is_written(condition.key), "%s is never written" % condition.key)


## Whether the state holds `key` once the chapter has begun.
func _is_written(key: StringName) -> bool:
	return (
		StoryChapters.prepared(_chapter.id).values.has(key)
		or _chapter.first_step().enter_changes.has(key)
	)


func test_orders_are_short_and_need_only_the_state() -> void:
	_each_chapter(func() -> void:
		for step: StoryStep in _chapter.steps:
			assert_eq(step.objective == "", step.id == &"end_card", step.id)
			_check_order(step.objective, step.target)
			_check_order(step.fetch_objective, step.target)
			assert_eq(step.fetch_objective != "", step.objective.contains("lid"), step.id)
			for later: StoryObjective in step.later_objectives:
				assert_ne(later.text, "")
				_check_order(later.text, later.target)
				for condition: StoryCondition in _with_parts(later.when):
					assert_has([StoryCondition.Kind.FLAG_IS, StoryCondition.Kind.FLAG_IS_NOT,
						StoryCondition.Kind.ALL_OF, StoryCondition.Kind.ANY_OF], condition.kind,
						"a guest knows no facts"))


func _check_order(text: String, target: StringName) -> void:
	assert_true(text == "" or text.ends_with("."), text)
	assert_lte(text.split(" ", false).size(), MAX_OBJECTIVE_WORDS, text)
	assert_true(target == &"" or target in _places(), "place %s" % target)


func test_lines_are_short_and_stay_long_enough_to_read() -> void:
	_each_chapter(func() -> void:
		for line: StoryLine in _chapter.lines:
			var words: int = line.text.split(" ", false).size()
			assert_between(words, 1, MAX_LINE_WORDS, line.text)
			assert_gte(line.hold_seconds, words * SECONDS_PER_WORD, line.text)
			assert_has(SPEAKERS[_chapter.id], line.speaker, line.id))


func test_only_the_lines_about_a_fight_print_during_one() -> void:
	_each_chapter(func() -> void:
		var urgent: Array = []
		for line: StoryLine in _chapter.lines:
			if line.urgent:
				urgent.append(line.id)
		assert_eq(urgent, URGENT[_chapter.id]))


func test_nothing_shown_names_an_animal() -> void:
	_each_chapter(func() -> void:
		var hidden: Array = ANIMAL_NAMES + HIDDEN_BESIDES[_chapter.id]
		var words: RegEx = RegEx.create_from_string("(?i)\\b(%s)\\b" % "|".join(hidden))
		assert_not_null(words.search("Mind Biscuit."), "the search itself works")
		for text: String in _every_text():
			assert_null(words.search(text), text))


## Who he is, is the question the second chapter ends with: its note says the
## name, its end card asks, and nobody else speaks of him.
func test_captain_is_only_in_the_note_and_the_question() -> void:
	_chapter = ChapterData.named("ch2")
	var naming: Array[String] = []
	for text: String in _every_text():
		if text.contains("Captain"):
			naming.append(text)
	assert_eq(naming, [
		"Who is Captain?", _chapter.get_line(&"note_walking").text,
	] as Array[String])


## Whoever starts with it has seen no other card: the first word is where.
func test_the_second_chapter_opens_with_the_place_it_counts() -> void:
	var opening: PackedStringArray = ChapterData.named("ch2").opening
	assert_eq(opening[0], ChapterData.named("ch1").end_card[0], "as the first one ended")
	assert_eq(opening.size(), 4)


func test_the_plans_words_are_kept() -> void:
	var plan: String = FileAccess.get_file_as_string("res://docs/story/story_plan.md")
	_chapter = ChapterData.named("ch2")
	var said: String = ""
	for line: StoryLine in _chapter.lines:
		if line.id != &"too_far":
			assert_true(_is_in(plan, line.text), line.text)
		said += line.text
	assert_false(_is_in(plan, said), "the search itself works")


## Whether every sentence of `text` stands in `plan`.
func _is_in(plan: String, text: String) -> bool:
	for sentence: String in text.split(". ", false):
		if not plan.contains(sentence.trim_suffix(".")):
			return false
	return true
