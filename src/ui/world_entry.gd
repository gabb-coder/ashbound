class_name WorldEntry
extends Node
## The part of the lobby menu that chooses what is played: the story, or free
## roam. It marks which of them is being played now, and can be changed only
## while offline: friends join after. A story that would be lost by the
## change, or by going to a friend's session, has to be given up twice, since
## nothing of it is saved yet.

const STORY_TEXT: String = "STORY"
const FREE_TEXT: String = "FREE ROAM"
const AGAIN_TEXT: String = "PRESS AGAIN TO START OVER"
const GIVE_UP_TEXT: String = "PRESS AGAIN TO END THE STORY"
const NOTE_START: String = "Start the story, then invite friends."
const NOTE_INVITE: String = "Now you can invite friends. The story is lost if you quit."
const NOTE_ONLINE: String = "Leave the session to change what is played."

## The player has chosen what is already being played: back to the game.
signal kept

## How long the second press is waited for, s.
@export var second_press_seconds: float = 4.0

## The button that has been pressed once, or null.
var _asked: Button
## What it said before that.
var _asked_text: String = ""
var _patience: Tween

@onready var _story_button: Button = %Story
@onready var _free_button: Button = %FreeRoam
@onready var _story_mark: Control = %StoryPlaying
@onready var _free_mark: Control = %FreeRoamPlaying
@onready var _note: Label = %WorldNote


func _ready() -> void:
	_story_button.pressed.connect(_on_story_pressed)
	_free_button.pressed.connect(_on_free_pressed)


## Brings it up to date. `busy`: in a session, or on the way to one.
func refresh(busy: bool) -> void:
	var in_story: bool = Story.is_active()
	_story_button.disabled = busy
	_free_button.disabled = busy
	_story_mark.visible = in_story and _asked != _story_button
	_free_mark.visible = not in_story and _asked != _free_button
	_story_button.text = AGAIN_TEXT if _asked == _story_button else STORY_TEXT
	_free_button.text = GIVE_UP_TEXT if _asked == _free_button else FREE_TEXT
	if busy:
		_note.text = NOTE_ONLINE
	else:
		_note.text = NOTE_INVITE if in_story else NOTE_START


## Marks the story as what the menu suggests.
func offer_story() -> void:
	_story_button.grab_focus()


## Whether `button`, which puts something else in place of the game, may do so
## now. If not, it says that it has to be pressed again.
func may_leave(button: Button) -> bool:
	return _is_sure(button)


## Takes back a first press.
func forget_press() -> void:
	if _patience != null:
		_patience.kill()
	if _asked != null:
		_asked.text = _asked_text
		_asked = null
		refresh(_story_button.disabled)


## Whether `button`, which goes to a friend's session, may do so now. If not,
## it says that it has to be pressed again.
func may_join(button: Button) -> bool:
	return _is_sure(button)


func _on_story_pressed() -> void:
	if _is_sure(_story_button):
		Story.start_story()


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
	refresh(button.disabled)
	_patience = create_tween()
	_patience.tween_interval(second_press_seconds)
	_patience.tween_callback(forget_press)
	return false


func _has_story_to_lose() -> bool:
	return Story.is_active() and Story.state.flag(StoryState.STEP) != EndCard.LAST_STEP
