class_name StoryPlace
extends Node3D
## A place the story speaks of where nothing has to stand: a corner of a
## yard, a gate. StoryDirectorWatch measures the crew's way to it, and the
## compass points there.

@export var place_id: StringName = &""


func _init() -> void:
	add_to_group(StoryLevel.PLACE_GROUP)
