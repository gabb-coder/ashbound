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
