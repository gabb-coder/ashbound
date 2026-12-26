class_name OpeningCard
extends Control
## A chapter's first words, a line each on black, for a chapter that has any
## (ChapterData.opening). It is up in the very frame the chapter changes, so
## nobody sees the light change or the crew being put in its new place, and
## it lies over everything but the menus. The game goes on under it, and the
## mouse stays with the game: this is not a menu.
##
## It lifts by itself, or sooner for a key once every line has been there to
## read, but not before there is ground to see.

@export var first_line_seconds: float = 0.4
@export var line_gap_seconds: float = 1.0
@export var line_fade_seconds: float = 0.5
## How long it stays black at the least, and unless a key is pressed, s. The
## last of four lines is there after 3.9 s.
@export var least_seconds: float = 4.0
@export var black_seconds: float = 5.6
## Ground that is not there by then is not waited for any longer, s.
@export var most_seconds: float = 12.0
@export var lift_seconds: float = 1.2
## A chapter that began longer ago than this is not opened any more, for one
## who joins late, s.
@export var new_within_seconds: float = 4.0

@export var line_font: Font
@export var line_font_size: int = 52

## The chapter this peer has last heard of.
var _chapter: StringName = &""
var _age: float = 0.0
## How old it was when it began to lift; INF until then.
var _lifts_at: float = INF
var _is_asked_to_lift: bool = false

@onready var _lines: VBoxContainer = %Lines


func _ready() -> void:
	add_to_group(SceneryViewSettings.COVER_GROUP)
	EventBus.story_step_changed.connect(_on_story_step_changed)
	hide()


## As its scene is put in place: a story that has just been made begins.
func begin() -> void:
	_chapter = Story.state.flag(StoryState.CHAPTER)
	# A guest still has what it played before; its host tells it the rest.
	if NetManager.is_host():
		_open_if_new()


## Whether nothing of the world can be seen.
func is_black() -> bool:
	return visible and _lifts_at == INF


## How much of the world it hides, 0 to 1 (SceneryViewSettings.COVER_GROUP).
func cover_share() -> float:
	return modulate.a if visible else 0.0


func _process(delta: float) -> void:
	if visible:
		_show_at(_age + delta)


func _input(event: InputEvent) -> void:
	# It takes nothing from the game: whoever starts to walk sees where.
	if is_black() and not GameState.menu_open and _is_press(event):
		_is_asked_to_lift = _is_asked_to_lift or _age >= least_seconds


func _on_story_step_changed(chapter: StringName, _step: StringName) -> void:
	if chapter != _chapter:
		_chapter = chapter
		_open_if_new()


func _open_if_new() -> void:
	var chapter: ChapterData = StoryHud.current_chapter()
	if chapter != null and not chapter.opening.is_empty() and _is_beginning(chapter):
		_play(chapter.opening)


## Whether the chapter has only just been put in place, so that nobody has
## carried out its first step yet, or began a moment ago.
func _is_beginning(chapter: ChapterData) -> bool:
	var first: StoryStep = chapter.first_step()
	if first == null or Story.state.flag(StoryState.STEP) != first.id:
		return false
	if Story.state.flag(StepRunner.STEP_ENTERED) != first.id:
		return true
	var can_tell: bool = NetManager.is_host() or NetManager.clock.is_synced()
	return can_tell and StepRunner.is_step_new(
		Story.state, NetManager.session_time(), new_within_seconds
	)


func _play(texts: PackedStringArray) -> void:
	for old: Node in _lines.get_children():
		_lines.remove_child(old)
		old.queue_free()
	for text: String in texts:
		var line: Label = Label.new()
		line.text = text
		line.add_theme_font_override(&"font", line_font)
		line.add_theme_font_size_override(&"font_size", line_font_size)
		_lines.add_child(line)
	_lifts_at = INF
	_is_asked_to_lift = false
	modulate.a = 1.0
	show()
	_show_at(0.0)


func _show_at(age: float) -> void:
	_age = age
	for index: int in _lines.get_child_count():
		var since: float = age - first_line_seconds - index * line_gap_seconds
		var line: Label = _lines.get_child(index)
		line.modulate.a = smoothstep(0.0, line_fade_seconds, since)
	if _lifts_at == INF and _may_lift():
		_lifts_at = age
	modulate.a = 1.0 - smoothstep(0.0, lift_seconds, age - _lifts_at)
	visible = modulate.a > 0.0


func _may_lift() -> bool:
	if _age < (least_seconds if _is_asked_to_lift else black_seconds):
		return false
	return _is_ground_there() or _age >= most_seconds


## The veil over missing ground has told the ground so.
static func _is_ground_there() -> bool:
	return ChunkManager.active == null or not ChunkManager.active.is_covered


static func _is_press(event: InputEvent) -> bool:
	var is_button: bool = (
		event is InputEventKey or event is InputEventMouseButton
		or event is InputEventJoypadButton
	)
	return is_button and event.is_pressed() and not event.is_echo()
