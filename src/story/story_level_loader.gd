class_name StoryLevelLoader
extends Node3D
## Has everything the story adds to the yard (story_level.tscn) as its child
## exactly while the story is what is played here. In place by the time the
## level is ready, and so before the monsters' ground is baked. On a guest
## it comes and goes as the host's kind of world is learnt.
##
## The scene is loaded only when it is wanted: free roam holds none of it.

const LEVEL_SCENE: String = "res://src/story/story_level.tscn"
const LEVEL_NAME: StringName = &"StoryLevel"

var _level: Node


func _ready() -> void:
	EventBus.world_kind_changed.connect(_fit.unbind(1))
	EventBus.session_started.connect(_on_session_started)
	_fit()


## What the story added, or null in free roam.
func get_level() -> Node:
	return _level


func _fit() -> void:
	var wanted: bool = GameState.world_kind == GameState.WorldKind.STORY
	if wanted and _level == null:
		_level = (load(LEVEL_SCENE) as PackedScene).instantiate()
		_level.name = LEVEL_NAME
		add_child(_level)
	elif not wanted and _level != null:
		_take_out()


## A guest that comes from a story of its own finds the host's afresh:
## nothing it had moved is where the host has it.
func _on_session_started() -> void:
	if not NetManager.is_host() and _level != null:
		_take_out()
		_fit()


func _take_out() -> void:
	remove_child(_level)
	_level.queue_free()
	_level = null
