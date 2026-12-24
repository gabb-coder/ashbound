class_name StoryChapters
extends RefCounted
## How one chapter follows another: the state a crew has that starts at a
## later one, and the host's going on from the end card.


## A story that starts at `chapter`, with everything the chapters before it
## leave behind (ChapterData.before). For Story.start_story().
static func prepared(chapter: StringName) -> StoryState:
	var story: StoryState = StoryState.new_story(chapter)
	var data: ChapterData = ChapterData.named(chapter)
	if data != null:
		story.apply(data.before)
	return story


## The chapter this peer may take the crew on to now, &"" for none: it is the
## host, or alone, and the chapter that is over has one after it.
static func next_chapter() -> StringName:
	if not Story.is_active() or not Story.is_host():
		return &""
	var over: ChapterData = ChapterData.named(Story.state.flag(StoryState.CHAPTER))
	if over == null or over.next == &"" or over.steps.is_empty():
		return &""
	if Story.state.flag(StoryState.STEP) != over.steps.back().id:
		return &""
	return over.next if ChapterData.named(over.next) != null else &""


## Host: the whole crew goes on to next_chapter(), in the scene it is in. One
## change of the state, so every peer has it at once; what follows from it
## (the crew's places, light, animals) is the director's and each part's own.
## Returns whether it did.
static func go_on() -> bool:
	var chapter: StringName = next_chapter()
	if chapter == &"":
		return false
	Story.change({
		StoryState.CHAPTER: chapter,
		StoryState.STEP: ChapterData.named(chapter).first_step().id,
	})
	return true
