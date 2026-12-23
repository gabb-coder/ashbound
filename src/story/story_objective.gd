class_name StoryObjective
extends Resource
## What the crew is told to do at one stage of a step.

## The stage: met from the state alone, since guests work it out too.
@export var when: StoryCondition
## A short order. Empty shows nothing.
@export var text: String = ""
## The place the compass points to. Empty for none.
@export var target: StringName = &""
