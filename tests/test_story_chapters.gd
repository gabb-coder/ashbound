extends GutTest
## Going on from one chapter to the next, and starting at a later one.


func before_each() -> void:
	Story.forget()
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")


func after_each() -> void:
	Story.forget()
	GameState.world_kind = GameState.WorldKind.FREE


func test_there_is_a_next_chapter_only_once_this_one_is_over() -> void:
	assert_eq(StoryChapters.next_chapter(), &"")
	assert_false(StoryChapters.go_on())
	assert_eq(Story.state.flag(StoryState.CHAPTER), &"ch1")
	Story.change({StoryState.STEP: &"end_card"})
	assert_eq(StoryChapters.next_chapter(), &"ch2")


func test_going_on_is_one_change_and_forgets_nothing() -> void:
	Story.change({StoryState.STEP: &"end_card", &"vent.two": &"lidded", &"knocked.tam": 2})
	var before: int = Story.state.revision
	assert_true(StoryChapters.go_on())
	assert_eq(Story.state.revision, before + 1)
	assert_eq(Story.state.flag(StoryState.CHAPTER), &"ch2")
	assert_eq(Story.state.flag(StoryState.STEP), &"walk_out")
	assert_eq(Story.state.flag(&"vent.two"), &"lidded")
	assert_eq(Story.state.count(&"knocked.tam"), 2)
	assert_false(StoryChapters.go_on(), "once")


func test_there_is_nothing_after_the_last_chapter() -> void:
	Story.state = StoryChapters.prepared(&"ch2")
	Story.change({StoryState.STEP: &"end_card"})
	assert_eq(StoryChapters.next_chapter(), &"")


func test_a_later_chapter_starts_with_what_was_left_behind() -> void:
	var chapter: ChapterData = ChapterData.named("ch2")
	var story: StoryState = StoryChapters.prepared(&"ch2")
	assert_eq(story.flag(StoryState.STEP), &"walk_out")
	for key: StringName in chapter.before:
		assert_eq(story.get_value(key), chapter.before[key], key)
	assert_true(StoryState.is_sound(story.values))


func test_free_roam_goes_nowhere() -> void:
	GameState.world_kind = GameState.WorldKind.FREE
	assert_eq(StoryChapters.next_chapter(), &"")


## Whoever starts at Chapter 2 finds the yard as whoever comes from Chapter 1
## left it, in everything that is looked at there.
func test_a_later_chapter_starts_where_the_one_before_it_ended() -> void:
	var play: StoryPlaythrough = StoryPlaythrough.new(
		ChapterData.named("ch1"), StoryState.new_story(&"ch1"))
	assert_true(play.play_to(&"end_card", 900.0))
	var prepared: StoryState = StoryChapters.prepared(&"ch2")
	var compared: int = 0
	for key: StringName in play.state.values:
		var start: String = String(key).get_slice(".", 0)
		if String(key).ends_with(StoryState.MOMENT_ENDING) or not start in ["vent", "peg", "cue"]:
			continue
		if String(key).ends_with(StoryState.SHARE_ENDING):
			assert_eq(prepared.get_value(key), 1.0, key)
		else:
			assert_eq(prepared.get_value(key), play.state.get_value(key), key)
		compared += 1
	assert_gt(compared, 14)
	# What Vent and PegFalls write beside: which lid lies on it, and how she
	# lies.
	for vent: StringName in LidPlace.VENTS:
		assert_true(LidPlace.has_lid(vent, prepared), vent)
		assert_ne(prepared.flag(StringName(vent + Vent.LID)), &"", vent)
	assert_true(prepared.get_value(StandingMan.PEG_LIES) is Vector3)
