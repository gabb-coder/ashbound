class_name ChapterData
extends Resource
## A chapter: its steps, the cues that can fire in any of them, and its
## printed lines.

@export var id: StringName = &""
## Shown on the title card.
@export var title: String = ""
## Shown on the end card, a line each.
@export var end_card: PackedStringArray = PackedStringArray()
## The least pause between two printed lines, s.
@export var line_gap_seconds: float = 0.6
## The first is where the chapter starts.
@export var steps: Array[StoryStep] = []
@export var cues: Array[StoryCue] = []
@export var lines: Array[StoryLine] = []


func first_step() -> StoryStep:
	return steps[0] if not steps.is_empty() else null


## The step with that id, or null.
func get_step(step_id: StringName) -> StoryStep:
	for step: StoryStep in steps:
		if step.id == step_id:
			return step
	return null


## The line with that id, or null.
func get_line(line_id: StringName) -> StoryLine:
	for line: StoryLine in lines:
		if line.id == line_id:
			return line
	return null
