class_name StoryHud
extends Control
## Has what the story adds to the screen (story_parts.tscn) as its child
## exactly while the story is what is played here, as StoryLevelLoader has
## what it adds to the yard. Free roam loads none of it.

const PARTS_SCENE: String = "res://src/ui/story/story_parts.tscn"
const CHAPTER_PATH: String = "res://src/story/content/%s/chapter.tres"

## The HUD's own, on which the story marks where to go.
@export var compass: HudCompass

var _parts: StoryParts


func _ready() -> void:
	EventBus.world_kind_changed.connect(_fit.unbind(1))
	EventBus.session_started.connect(_on_session_started)
	_fit()


## The chapter being played, or null.
static func current_chapter() -> ChapterData:
	var id: String = Story.state.flag(StoryState.CHAPTER)
	var path: String = CHAPTER_PATH % id
	# The name can come from another player's machine.
	if not id.is_valid_ascii_identifier() or not ResourceLoader.exists(path):
		return null
	return load(path) as ChapterData


## What the story shows, or null in free roam.
func get_parts() -> StoryParts:
	return _parts


func _fit() -> void:
	var wanted: bool = Story.is_active()
	if wanted and _parts == null:
		_parts = (load(PARTS_SCENE) as PackedScene).instantiate()
		_parts.objective.compass = compass
		add_child(_parts)
	elif not wanted and _parts != null:
		_take_out()


## A guest that comes from a story of its own sees the host's from the start:
## no line, card or order of its own is left standing.
func _on_session_started() -> void:
	if not NetManager.is_host() and _parts != null:
		_take_out()
		EndCard.forget_leaving()
		_fit()


func _take_out() -> void:
	compass.point_nowhere()
	remove_child(_parts)
	_parts.queue_free()
	_parts = null
