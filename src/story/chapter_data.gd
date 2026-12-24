class_name ChapterData
extends Resource
## A chapter: its steps, the cues that can fire in any of them, and its
## printed lines. Kept as `content/<id>/chapter.tres`.

const PATH: String = "res://src/story/content/%s/chapter.tres"

@export var id: StringName = &""
## Shown on the title card.
@export var title: String = ""
## The step whose beginning brings the title card up.
@export var title_step: StringName = &""
## Shown on black as the chapter begins, a line each. None: no black.
@export var opening: PackedStringArray = PackedStringArray()
## Shown on the end card, a line each.
@export var end_card: PackedStringArray = PackedStringArray()
## The least pause between two printed lines, s.
@export var line_gap_seconds: float = 0.6
## The first is where the chapter starts.
@export var steps: Array[StoryStep] = []
@export var cues: Array[StoryCue] = []
@export var lines: Array[StoryLine] = []

@export_group("Where and in what light")
@export var places: ChapterPlaces
## Null for the sandbox's own light.
@export var look: Look

@export_group("Between chapters")
## The chapter the host may go on to from this one's end card. Empty: none.
@export var next: StringName = &""
## What the chapters before have left as they were, for a crew that starts
## here: key to value (StoryState).
@export var before: Dictionary = {}


## The chapter called `chapter_id`, or null.
static func named(chapter_id: String) -> ChapterData:
	var path: String = PATH % chapter_id
	# The name can come from another player's machine.
	if not chapter_id.is_valid_ascii_identifier() or not ResourceLoader.exists(path):
		return null
	return load(path) as ChapterData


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
