extends GutTest
## AcreStates against Chapter 2's own content: what it says has happened by a
## step is what the content has happen, by names that are there.


func test_every_step_is_one_of_the_chapters() -> void:
	var chapter: ChapterData = ChapterData.named(AcreStates.CHAPTER)
	for step: StringName in AcreStates.CUES.keys() + AcreStates.DEEDS.keys():
		assert_not_null(chapter.get_step(step), "there is a step %s" % step)


func test_every_cue_is_one_of_the_chapters() -> void:
	var cues: Array = ChapterData.named(AcreStates.CHAPTER).cues.map(
		func(cue: StoryCue) -> StringName: return cue.id)
	for step: StringName in AcreStates.CUES:
		for cue: StringName in AcreStates.CUES[step]:
			assert_has(cues, cue)


func test_the_crew_wakes_at_the_ledge_from_the_house_on() -> void:
	var chapter: ChapterData = ChapterData.named(AcreStates.CHAPTER)
	for step: StringName in [&"house", &"tile_yard", &"marks", &"wind"]:
		var place: StoryWakePlace = StoryStarts.last_reached(chapter.places, AcreStates.at(step))
		assert_eq(place.id, &"man.ledge", "at %s" % step)


func test_a_step_waits_for_its_own_lines_only() -> void:
	var values: Dictionary = AcreStates.at(&"tile_yard").values
	assert_eq(values[StoryLine.flag_key(&"too_far")], StoryLine.SAID)
	assert_eq(values[StoryLine.flag_key(&"coats_gone")], StoryLine.WAITING)
	assert_does_not_have(values, StoryLine.flag_key(&"one_of_them"))


func test_what_is_yet_to_come_has_not_happened() -> void:
	var story: StoryState = AcreStates.at(&"tile_yard")
	assert_eq(story.flag(&"man.three"), &"up")
	assert_eq(story.flag(&"coat"), &"unseen")
	assert_eq(story.flag(&"note.tag"), &"unread")
	assert_eq(AcreStates.at(&"wind").flag(&"note.tag"), &"read")
