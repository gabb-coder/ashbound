class_name WorldEntry
extends Node
## The part of the lobby menu that chooses what is played: a chapter of the
## story, or free roam. It marks which of them is being played now, and can
## be changed only while offline: friends join after. A story that would be
## lost by the change, or by going to a friend's session, has to be given up
## twice, since nothing of it is saved yet.
##
## Once a chapter is over, the button of the one after it takes the whole
## crew on instead, in a session too, for a host who has left the end card.

## Between a chapter's number and its title.
const NAME_BREAK: String = "  -  "
const FREE_TEXT: String = "FREE ROAM"
const GO_ON_FORMAT: String = EndChoices.GO_ON_FORMAT
const AGAIN_TEXT: String = "PRESS AGAIN TO START OVER"
const OTHER_CHAPTER_TEXT: String = "PRESS AGAIN TO LEAVE THIS ONE"
const GIVE_UP_TEXT: String = "PRESS AGAIN TO END THE STORY"
const NOTE_START: String = "Start the story, then invite friends."
const NOTE_INVITE: String = "Now you can invite friends. The story is lost if you quit."
const NOTE_ONLINE: String = "Leave the session to change what is played."
const NOTE_GO_ON: String = "Everyone in the session goes on together."

## The player has chosen what is already being played: back to the game.
signal kept

## How long the second press is waited for, s.
@export var second_press_seconds: float = 4.0

## The button that has been pressed once, or null.
var _asked: Button
## What it said before that.
var _asked_text: String = ""
var _patience: Tween

## The chapters there are, in the order they are played, each with its
## button. What the button says in the scene is its name.
@onready var _buttons: Dictionary[StringName, Button] = {&"ch1": %Story, &"ch2": %ColdAcre}
@onready var _names: Dictionary[StringName, String] = _read_names()
@onready var _free_button: Button = %FreeRoam
@onready var _note: Label = %WorldNote


func _ready() -> void:
	for chapter: StringName in _buttons:
		_buttons[chapter].pressed.connect(_on_chapter_pressed.bind(chapter))
	_free_button.pressed.connect(_on_free_pressed)


## Brings it up to date. `busy`: in a session, or on the way to one.
func refresh(busy: bool) -> void:
	var playing: StringName = Story.state.flag(StoryState.CHAPTER) if Story.is_active() else &""
	var next: StringName = StoryChapters.next_chapter()
	for chapter: StringName in _buttons:
		var button: Button = _buttons[chapter]
		button.disabled = busy and chapter != next
		button.text = _text_of(chapter, playing, next)
		_mark_of(button).visible = chapter == playing and _asked != button
	_free_button.disabled = busy
	_free_button.text = GIVE_UP_TEXT if _asked == _free_button else FREE_TEXT
	_mark_of(_free_button).visible = not Story.is_active() and _asked != _free_button
	if busy:
		_note.text = NOTE_GO_ON if next != &"" else NOTE_ONLINE
	else:
		_note.text = NOTE_INVITE if Story.is_active() else NOTE_START


## Marks the story's beginning as what the menu suggests.
func offer_story() -> void:
	_buttons[&"ch1"].grab_focus()


## Whether `button`, which puts something else in place of the game or goes to
## a friend's session, may do so now. If not, it says that it has to be
## pressed again.
func may_leave(button: Button) -> bool:
	return _is_sure(button)


## Takes back a first press.
func forget_press() -> void:
	if _patience != null:
		_patience.kill()
	if _asked != null:
		_asked.text = _asked_text
		_asked = null
		refresh(_free_button.disabled)


func _on_chapter_pressed(chapter: StringName) -> void:
	if StoryChapters.next_chapter() == chapter:
		forget_press()
		StoryChapters.go_on()
		kept.emit()
	elif _is_sure(_buttons[chapter]):
		Story.start_story(chapter)


func _on_free_pressed() -> void:
	if not Story.is_active():
		kept.emit()
	elif _is_sure(_free_button):
		Story.start_free_roam()


## Whether `button` may do what it says: there is no story to lose, or it has
## been pressed a second time.
func _is_sure(button: Button) -> bool:
	var is_second: bool = _asked == button
	forget_press()
	if is_second or not _has_story_to_lose():
		return true
	_asked = button
	_asked_text = button.text
	button.text = GIVE_UP_TEXT
	refresh(_free_button.disabled)
	_patience = create_tween()
	_patience.tween_interval(second_press_seconds)
	_patience.tween_callback(forget_press)
	return false


func _text_of(chapter: StringName, playing: StringName, next: StringName) -> String:
	if chapter == next:
		return GO_ON_FORMAT % _names[chapter].get_slice(NAME_BREAK, 1)
	if _asked == _buttons[chapter]:
		return AGAIN_TEXT if chapter == playing else OTHER_CHAPTER_TEXT
	return _names[chapter]


func _read_names() -> Dictionary[StringName, String]:
	var names: Dictionary[StringName, String] = {}
	for chapter: StringName in _buttons:
		names[chapter] = _buttons[chapter].text
	return names


## The words "playing now" on `button`.
static func _mark_of(button: Button) -> Control:
	return button.get_node(^"Playing")


func _has_story_to_lose() -> bool:
	return Story.is_active() and Story.state.flag(StoryState.STEP) != EndCard.LAST_STEP
