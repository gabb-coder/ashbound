class_name EndCard
extends Control
## The end of a chapter: black, then what the chapter leaves you with, a line
## at a time, then where to go (EndChoices). While it is up it counts as a menu
## (GameState.menu_open): the body stands still and the mouse is free.
##
## It comes while the fingers are still on the keys one runs with, so only a
## clear yes takes the choice that is marked: Enter, Space, E or a click. Esc
## always goes to the menu. Any other key only shows the rest of the card at
## once, and then there is time to read it before anything is an answer. When the
## host goes on, the card comes down by itself.

const LAST_STEP: StringName = &"end_card"
## Keys that say nothing by themselves.
const MODIFIERS: Array[Key] = [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK]
## What says yes to the choice that is marked.
const YES_ACTIONS: Array[StringName] = [&"ui_accept", &"interact"]
## What moves the mark from one choice to the other.
const MARK_ACTIONS: Array[StringName] = [
	&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev",
]

## How long the world takes to go black, s.
@export var black_seconds: float = 2.5
## When the first line comes, and how long after it each of the others, s.
@export var first_line_seconds: float = 3.2
@export var line_gap_seconds: float = 2.0
@export var line_fade_seconds: float = 0.9
## The choices come so long after the last line, s.
@export var choice_gap_seconds: float = 2.0
## Keys do nothing before this, so that one meant for the game is not taken
## for an answer. After it, one shows the rest of the card at once, s.
@export var deaf_seconds: float = 4.0
## Nor is one an answer sooner than this after the choices came, s.
@export var answer_after_seconds: float = 0.7
## Nor than this after a key has shown them all at once, with lines nobody has
## had the time to read yet, s.
@export var read_after_skip_seconds: float = 2.5
@export var leave_seconds: float = 0.5

@export var line_font: Font
@export var line_font_size: int = 40

## Whether the player has already gone on from this chapter's end. Kept over
## a change of scene: the host may leave after that.
static var _has_left: bool = false

var _is_watching: bool = false
var _is_up: bool = false
var _age: float = 0.0
var _is_skipped: bool = false

@onready var _black: ColorRect = %Black
@onready var _heading: Label = %Heading
@onready var _rule: Control = %Rule
@onready var _lines: VBoxContainer = %Lines
@onready var _choices: EndChoices = %Choices


func _ready() -> void:
	EventBus.story_changed.connect(_look.unbind(2))
	EventBus.menu_visibility_changed.connect(_on_menu_visibility_changed)
	for choice: EndChoices.Choice in EndChoices.Choice.values():
		_choices.button_of(choice).pressed.connect(_take.bind(choice))
	hide()


func _exit_tree() -> void:
	if _is_up:
		GameState.menu_open = false


## Before another story: its end has not been seen.
static func forget_leaving() -> void:
	_has_left = false


## From now on it comes when the chapter is at its end, or at once if it is.
func begin() -> void:
	_is_watching = true
	_look()


func is_up() -> bool:
	return _is_up


## Whether the choices are there to be taken.
func can_answer() -> bool:
	var after: float = read_after_skip_seconds if _is_skipped else answer_after_seconds
	return _is_up and _age >= _choices_at() + after


func _process(delta: float) -> void:
	if _is_up:
		_show_at(_age + delta)
	elif visible:
		modulate.a = move_toward(modulate.a, 0.0, delta / leave_seconds)
		visible = modulate.a > 0.0


func _input(event: InputEvent) -> void:
	if not _is_up or not _is_key_press(event) or LobbyMenu.is_open_in(get_tree()):
		return
	if can_answer() and _is_moving_the_mark(event):
		return
	get_viewport().set_input_as_handled()
	if event.is_echo():
		return
	if can_answer():
		_answer(event)
	elif _age >= deaf_seconds and _age < _choices_at():
		_is_skipped = true
		_show_at(_choices_at())


func _look() -> void:
	if Story.state.flag(StoryState.STEP) != LAST_STEP:
		_has_left = false
		if _is_up:
			_give_the_game_back()
	elif _is_watching and not _is_up and not _has_left:
		# A menu that is open is read first.
		if not GameState.menu_open:
			_come()


func _come() -> void:
	var chapter: ChapterData = StoryHud.current_chapter()
	if chapter == null:
		return
	_is_up = true
	_is_skipped = false
	GameState.menu_open = true
	_write(chapter.end_card)
	_choices.fit(chapter)
	modulate.a = 1.0
	show()
	_show_at(0.0)


func _write(texts: PackedStringArray) -> void:
	_heading.text = texts[0].trim_suffix(".").to_upper() if not texts.is_empty() else ""
	for old: Node in _lines.get_children():
		_lines.remove_child(old)
		old.queue_free()
	for text: String in texts.slice(1):
		var line: Label = Label.new()
		line.text = text
		line.add_theme_font_override(&"font", line_font)
		line.add_theme_font_size_override(&"font_size", line_font_size)
		_lines.add_child(line)


func _show_at(age: float) -> void:
	var had_choices: bool = _choices.visible
	_age = age
	_black.color.a = smoothstep(0.0, black_seconds, age)
	_heading.modulate.a = _line_level(0)
	_rule.modulate.a = _line_level(0)
	for index: int in _lines.get_child_count():
		(_lines.get_child(index) as Label).modulate.a = _line_level(index + 1)
	_choices.visible = age >= _choices_at()
	_choices.modulate.a = smoothstep(0.0, line_fade_seconds, age - _choices_at())
	if _choices.visible and not had_choices:
		_choices.mark_first()


## How far line `index` has come, 0 to 1; the heading is the first.
func _line_level(index: int) -> float:
	var comes_at: float = first_line_seconds + index * line_gap_seconds
	var is_skipped: bool = _age >= _choices_at()
	return 1.0 if is_skipped else smoothstep(0.0, line_fade_seconds, _age - comes_at)


func _choices_at() -> float:
	return first_line_seconds + _lines.get_child_count() * line_gap_seconds + choice_gap_seconds


func _answer(event: InputEvent) -> void:
	var choice: EndChoices.Choice = _choices.marked()
	if event.is_action(&"ui_cancel"):
		choice = EndChoices.Choice.TO_MENU
	elif not _is_one_of(event, YES_ACTIONS):
		return
	_choices.button_of(choice).pressed.emit()


func _take(choice: EndChoices.Choice) -> void:
	if not can_answer():
		return
	match choice:
		EndChoices.Choice.GO_ON:
			# The change of the story takes the card down, as on every peer.
			StoryChapters.go_on()
		EndChoices.Choice.TO_MENU:
			_is_up = false
			_has_left = true
			EventBus.menu_requested.emit()
		EndChoices.Choice.STAY:
			_has_left = true
			_give_the_game_back()


## The card goes. A menu that is open over it stays, and keeps the game.
func _give_the_game_back() -> void:
	_is_up = false
	if not LobbyMenu.is_open_in(get_tree()):
		GameState.menu_open = false


## Another menu that closes leaves the game to this one, once everyone has
## heard that it closed.
func _on_menu_visibility_changed(is_open: bool) -> void:
	if not is_open:
		_take_over.call_deferred()


func _take_over() -> void:
	if GameState.menu_open or not is_inside_tree():
		return
	if _is_up:
		GameState.menu_open = true
		if _choices.visible:
			# What was marked lost its mark to the menu.
			_choices.mark_first()
	else:
		_look()


static func _is_key_press(event: InputEvent) -> bool:
	var key: InputEventKey = event as InputEventKey
	if key != null:
		return key.pressed and not MODIFIERS.has(key.keycode)
	return event is InputEventJoypadButton and event.is_pressed()


static func _is_moving_the_mark(event: InputEvent) -> bool:
	return _is_one_of(event, MARK_ACTIONS)


static func _is_one_of(event: InputEvent, actions: Array[StringName]) -> bool:
	return actions.any(func(action: StringName) -> bool: return event.is_action(action))
