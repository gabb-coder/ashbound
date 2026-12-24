extends GutTest
## What a story's state holds, and what it takes in from outside.


func test_a_new_story_starts_at_its_chapters_first_step() -> void:
	var story: StoryState = StoryState.new_story(&"ch1")
	assert_eq(story.flag(&"chapter"), &"ch1")
	assert_eq(story.flag(&"step"), &"walk_in")
	assert_eq(story.flag(&"vent.six"), StoryState.LID_OPEN)
	assert_eq(story.flag(&"fetcher.20"), &"unmet")
	assert_eq(story.count(&"crew.fallen"), 0)
	assert_eq(story.revision, 0)
	assert_eq(story.content_version, StoryState.CONTENT_VERSION)
	assert_true(StoryState.is_sound(story.values), "it holds only what it would take in")


func test_reading_what_is_not_there_or_is_something_else() -> void:
	var story: StoryState = StoryState.new()
	assert_eq(story.flag(&"nothing"), &"")
	assert_eq(story.count(&"nothing"), 0)
	assert_null(story.get_value(&"nothing"))
	assert_eq(story.get_value(&"nothing", 3.0), 3.0)
	story.apply({&"some.count": 4, &"some.name": &"four"})
	assert_eq(story.flag(&"some.count"), &"")
	assert_eq(story.count(&"some.name"), 0)


func test_it_survives_the_trip_through_a_message() -> void:
	var story: StoryState = StoryState.new_story(&"ch1")
	story.apply({
		&"vent.two": StoryState.LID_SET, &"vent.two.packed": 0.4, &"stone.at": 12.5,
		&"cue.clang": true, &"knocked.tam": 3, &"scrap": "a word", &"seen_at": Vector3(1.0, 2.0, 3.0),
	})
	story.revision = 17
	var bytes: PackedByteArray = var_to_bytes(story.to_dictionary())
	var other: StoryState = StoryState.from_dictionary(bytes_to_var(bytes))
	assert_not_null(other)
	assert_eq(other.revision, 17)
	assert_eq(other.values, story.values)
	assert_eq(other.differing(story.values), {}, "of the same types, too")


func test_a_copy_is_its_own() -> void:
	var story: StoryState = StoryState.new_story(&"ch1")
	story.copy().apply({&"step": &"lid_two"})
	var written: Dictionary = story.to_dictionary()
	written["values"][&"step"] = &"peg"
	assert_eq(story.flag(&"step"), &"walk_in")


func test_only_what_differs_counts_as_a_change() -> void:
	var story: StoryState = StoryState.new()
	story.apply({&"a": 1, &"b": &"x", &"c": 0.5})
	var differ: Dictionary = story.differing({&"a": 1, &"b": &"y", &"c": 0.5, &"d": false})
	assert_eq(differ, {&"b": &"y", &"d": false})
	assert_eq(story.differing({&"a": 1.0, &"b": 3}).size(), 2, "of another type is another value")


func test_junk_is_no_story() -> void:
	var sound: Dictionary = StoryState.new_story(&"ch1").to_dictionary()
	assert_not_null(StoryState.from_dictionary(sound))
	assert_null(StoryState.from_dictionary({}))
	for wrong: Array in [
		["content_version", "1"], ["content_version", -1], ["content_version", null],
		["revision", 1.5], ["revision", -4], ["values", []], ["values", null],
		["values", {1: 2}], ["values", {null: true}], ["values", {"": true}],
		["values", {"k".repeat(StoryState.MAX_NAME_LENGTH + 1): true}],
	]:
		var data: Dictionary = sound.duplicate(true)
		data[wrong[0]] = wrong[1]
		assert_null(StoryState.from_dictionary(data), str(wrong).left(60))


func test_junk_values_are_not_taken() -> void:
	for wrong: Array in [
		[&"chapter", 1], [&"step", null], [&"step", "s".repeat(80)], [&"checkpoint", "here"],
		[&"vent.two", &"gone"], [&"vent.two", 1], [&"vent.two.packed", 1.5],
		[&"vent.two.packed", -0.1], [&"vent.two.packed", NAN], [&"vent.two.packed", 1],
		[&"stone.at", INF], [&"stone.at", &"now"], [&"peg", &"sideways"], [&"peg", true],
		[&"fetcher.1", &"tame"], [&"knocked.tam", -1], [&"knocked.tam", 1.0],
		[&"crew.fallen", StoryState.MAX_COUNT + 1], [&"other", NAN], [&"other", [1]],
		[&"other", {}], [&"other", Vector3(0.0, NAN, 0.0)], [&"other", Vector2.ONE],
		[&"other", "t".repeat(StoryState.MAX_TEXT_LENGTH + 1)],
	]:
		assert_false(StoryState.is_sound({wrong[0]: wrong[1]}), str(wrong).left(60))
	var many: Dictionary = {}
	for number: int in StoryState.MAX_KEYS + 1:
		many["key%d" % number] = number
	assert_false(StoryState.is_sound(many))


func test_moments_are_forgotten_and_nothing_else() -> void:
	var story: StoryState = StoryState.new()
	story.apply({&"stone.at": 12.5, &"vent.five.lit.at": 3.0, &"vent.two.packed": 0.5, &"hat": true})
	story.forget_moments()
	assert_eq(story.values, {&"vent.two.packed": 0.5, &"hat": true})


func test_an_unfinished_lid_comes_off_and_keeps_its_progress() -> void:
	var story: StoryState = StoryState.new_story(&"ch1")
	story.apply({
		&"vent.two": StoryState.LID_LIDDED, &"vent.two.packed": 1.0,
		&"vent.five": StoryState.LID_SET, &"vent.five.packed": 0.6,
	})
	story.lift_unfinished_lids()
	assert_eq(story.flag(&"vent.two"), StoryState.LID_LIDDED)
	assert_eq(story.flag(&"vent.five"), StoryState.LID_OPEN)
	assert_eq(story.get_value(&"vent.five.packed"), 0.6)


func test_what_the_fields_and_the_farm_may_stand_at() -> void:
	for right: Array in [
		[&"man.three", &"down"], [&"man.three.packed", 0.4], [&"note.tag", &"read"],
		[&"coat", &"seen"], [&"tin", &"rung"],
	]:
		assert_true(StoryState.is_sound({right[0]: right[1]}), right[0])
	for wrong: Array in [
		[&"man.three", &"gone"], [&"man.three.packed", 1.5], [&"note.tag", 1],
		[&"coat", &"read"], [&"tin", true],
	]:
		assert_false(StoryState.is_sound({wrong[0]: wrong[1]}), wrong[0])


func test_each_chapter_begins_with_its_first_step() -> void:
	for chapter: StringName in StoryState.FIRST_STEPS:
		assert_eq(ChapterData.named(chapter).first_step().id, StoryState.FIRST_STEPS[chapter])


## One that was forgotten there would begin with no step and no order.
func test_every_chapter_there_is_has_its_first_step_here() -> void:
	var chapters: PackedStringArray = []
	for folder: String in DirAccess.get_directories_at("res://src/story/content"):
		if ChapterData.named(folder) != null:
			chapters.append(folder)
	assert_gt(chapters.size(), 1)
	for chapter: String in chapters:
		assert_has(StoryState.FIRST_STEPS, StringName(chapter))
