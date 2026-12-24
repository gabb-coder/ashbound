class_name StoryCuedLine
extends Resource
## A printed line and how long after its step or cue it may start.

## The StoryLine's id.
@export var line: StringName = &""
## The least wait before it starts, s. It can be longer: lines take turns.
@export var delay: float = 0.0
## The step it belongs to, if it makes no sense after it: still waiting when
## the crew has gone on, it is never printed, and counts as said.
@export var only_in: StringName = &""
