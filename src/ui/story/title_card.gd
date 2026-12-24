class_name TitleCard
extends Control
## The story's name and the chapter's, once, as the step begins that the
## chapter names for it (ChapterData.title_step). It stands clear of the
## crosshair, and the game goes on under it.

## A step that began longer ago than this is an old one, told late, s.
@export var new_within_seconds: float = 4.0
@export var fade_in_seconds: float = 1.2
@export var hold_seconds: float = 3.6
@export var fade_out_seconds: float = 1.4
## How much its rule grows while it is up, share of its width.
@export var rule_from: float = 0.25

var _age: float = INF

@onready var _title: Label = %Title
@onready var _rule: Control = %Rule


func _ready() -> void:
	EventBus.story_step_changed.connect(_on_story_step_changed)
	hide()


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	modulate.a = CardFade.level(_age, fade_in_seconds, hold_seconds, fade_out_seconds)
	_rule.pivot_offset = _rule.size * 0.5
	_rule.scale.x = lerpf(rule_from, 1.0, 1.0 - exp(-1.6 * _age))
	visible = not CardFade.is_over(_age, fade_in_seconds, hold_seconds, fade_out_seconds)


func get_title() -> String:
	return _title.text


func play(title: String) -> void:
	_title.text = title.to_upper()
	_age = 0.0
	modulate.a = 0.0
	show()


func _on_story_step_changed(_chapter: StringName, step: StringName) -> void:
	var can_tell: bool = NetManager.is_host() or NetManager.clock.is_synced()
	var chapter: ChapterData = StoryHud.current_chapter()
	if chapter == null or step == &"" or step != chapter.title_step or not can_tell:
		return
	if StepRunner.is_step_new(Story.state, NetManager.session_time(), new_within_seconds):
		play(chapter.title)
