class_name AcreStates
extends RefCounted
## The story as a crew has it that has played Chapter 2, step by step and
## without fighting, as far as the beginning of a step.

const CHAPTER: StringName = &"ch2"
## What the crew has set off before each step begins, and what it did itself.
const CUES: Dictionary[StringName, Array] = {
	&"fallen_man": [&"at_one", &"at_two"],
	&"uphill": [&"by_three", &"at_three"],
	&"house": [&"far_howl", &"at_four", &"at_five", &"at_ledge"],
	&"tile_yard": [&"in_kitchen", &"hooks_seen"],
	&"marks": [&"sheet"],
	&"end_card": [&"wind"],
}
const DEEDS: Dictionary[StringName, Dictionary] = {
	&"uphill": {&"man.three": &"up"},
	&"marks": {&"tin": &"rung", &"coat": &"seen"},
	&"note": {&"note.tag": &"read"},
}


## The story as `step_id` begins, but for the moments, which going on from it
## forgets anyway. What the step itself changes is in it, and its lines are
## waiting.
static func at(step_id: StringName) -> StoryState:
	var story: StoryState = StoryChapters.prepared(CHAPTER)
	for step: StoryStep in ChapterData.named(CHAPTER).steps:
		for cue: StringName in CUES.get(step.id, []):
			story.apply({StoryCue.flag_key(cue): StoryCue.FIRED})
		story.apply(step.enter_changes)
		story.apply(DEEDS.get(step.id, {}))
		var line_is: StringName = StoryLine.WAITING if step.id == step_id else StoryLine.SAID
		for cued: StoryCuedLine in step.enter_lines:
			story.apply({StoryLine.flag_key(cued.line): line_is})
		if step.id == step_id:
			break
	story.apply({StoryState.STEP: step_id, StepRunner.STEP_ENTERED: step_id})
	return story
