class_name CueSound
extends Node3D
## A sound that one of the chapter's cues calls for, made once from where
## this node is, on every peer: a howl from beyond the haze, a stone. A peer
## that is told of the cue only later, on joining, hears nothing.

@export var cue: StringName = &""
@export var sound: SoundSet
@export_range(0.0, 1.0) var loudness: float = 1.0
@export var feel: StoryFeel


func _ready() -> void:
	EventBus.story_changed.connect(_on_story_changed)


func _on_story_changed(key: StringName, value: Variant) -> void:
	if key != StoryCue.flag_key(cue) or value != StoryCue.FIRED or not is_inside_tree():
		return
	if StoryClock.since(StoryCue.moment_key(cue)) <= feel.fresh_seconds:
		Sounds.make(sound, WorldOrigin.to_world(global_position), loudness, 0, "cue %s" % cue)
