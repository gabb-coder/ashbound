class_name RoomEntry
extends SessionEntry
## Sessions by room code, as the browser game has them (RoomService). Before
## one, the player asks for a room or types a friend's code; in one, a card
## shows the code to pass on. A page opened from an invite link comes with
## the code filled in.

## How long the copy button says that it worked, s.
@export var copied_seconds: float = 2.0
## How strongly a code that does not work shows.
@export_range(0.0, 1.0) var stale_code_alpha: float = 0.4

var rooms: RoomService = NetManager.rooms

## What this menu itself has to say. It goes before what `rooms` reports.
var _message: String = ""
## The code this host's room had when it asked for one. Empty at other times.
var _code_before: String = ""
var _copied: Tween

@onready var _host_button: Button = %Host
@onready var _join_button: Button = %Join
@onready var _code_row: Control = %RoomRow
@onready var _code_edit: LineEdit = %RoomCode
@onready var _card: Control = %RoomCard
@onready var _code_shown: Label = %RoomCodeShown
@onready var _note: Label = %RoomNote
@onready var _copy_button: Button = %CopyLink
@onready var _reopen_button: Button = %ReopenRoom
@onready var _new_code_button: Button = %NewCode


func begin() -> void:
	%AddressRow.hide()
	%PortRow.hide()
	if not rooms.is_supported():
		for control: Control in [_host_button, _join_button, %Leave, %Roster]:
			control.hide()
		_message = RoomTexts.UNAVAILABLE
		return
	_host_button.text = RoomTexts.HOST
	_join_button.text = RoomTexts.JOIN
	_new_code_button.text = RoomTexts.NEW_CODE
	_code_edit.text_changed.connect(_on_code_typed)
	_code_edit.text_submitted.connect(_join_button.pressed.emit.unbind(1))
	rooms.page.pasted.connect(_on_pasted)
	_copy_button.pressed.connect(_on_copy_pressed)
	_reopen_button.pressed.connect(rooms.reopen_room)
	_new_code_button.pressed.connect(rooms.change_code)
	EventBus.room_changed.connect(_on_room_changed)
	EventBus.host_silent_changed.connect(changed.emit.unbind(1))
	_code_edit.text = rooms.page.room_in_link()
	if _is_invited():
		_message = RoomTexts.INVITED % _code_edit.text


func host() -> void:
	_message = "" if rooms.open_room() == OK else RoomTexts.UNAVAILABLE


func join() -> void:
	match rooms.join_room(_code_edit.text):
		OK:
			_message = ""
		ERR_INVALID_PARAMETER:
			_message = RoomTexts.NO_CODE if _code_edit.text.is_empty() else RoomTexts.BAD_CODE
		_:
			_message = RoomTexts.UNAVAILABLE


func leave() -> void:
	if is_connecting():
		rooms.cancel()
	else:
		NetManager.leave_game()


func take_session_end(reason: StringName) -> void:
	match reason:
		NetManager.END_HOST_DISCONNECTED:
			_message = RoomTexts.HOST_GONE
		NetManager.END_OTHER_VERSION:
			_message = RoomTexts.PROBLEMS[RoomService.Problem.OTHER_BUILD]
		_:
			_message = ""


func is_busy() -> bool:
	return rooms.state != RoomService.State.IDLE


func is_connecting() -> bool:
	match rooms.state:
		RoomService.State.OPENING:
			return not NetManager.is_online()
		RoomService.State.LOOKING, RoomService.State.LINKING:
			return true
	return false


func status_text() -> String:
	return RoomTexts.status(rooms)


func message() -> String:
	return RoomTexts.report(rooms) if _message.is_empty() else _message


func leave_text() -> String:
	var hosting: bool = is_busy() and rooms.state != RoomService.State.JOINED
	return RoomTexts.END if hosting else RoomTexts.LEAVE


func refresh() -> void:
	if not rooms.is_supported():
		return
	var in_room: bool = is_busy() and not is_connecting()
	for control: Control in [_host_button, _code_row, _join_button]:
		control.visible = not in_room
	_card.visible = in_room
	_code_edit.editable = not is_busy()
	var is_open: bool = [RoomService.State.OPEN, RoomService.State.JOINED].has(rooms.state)
	_code_shown.text = rooms.code
	_code_shown.modulate.a = 1.0 if is_open else stale_code_alpha
	_note.text = RoomTexts.note(rooms)
	_copy_button.visible = is_open
	_reopen_button.visible = not is_open
	_new_code_button.visible = rooms.state == RoomService.State.OPEN
	_reopen_button.disabled = rooms.state != RoomService.State.CLOSED


func first_control() -> Control:
	return _join_button if _is_invited() and not is_busy() else null


func _is_invited() -> bool:
	return rooms.is_supported() and not rooms.page.room_in_link().is_empty()


## The button that had the keyboard's focus may have gone with the change.
## A closed menu must not take it: keys then belong to the game.
func _keep_focus() -> void:
	if not GameState.menu_open:
		return
	var focused: Control = _card.get_viewport().gui_get_focus_owner()
	var button: Button = focused as Button
	if focused == null or (button != null and button.disabled):
		%Close.grab_focus()


## A field that could not be edited for a while takes no keys after it, though
## it still has the focus. A code that found no room is marked, for another to
## take its place.
func _go_on_typing(state: int) -> void:
	if state == RoomService.State.IDLE and GameState.menu_open and _code_edit.has_focus():
		_code_edit.edit()
		_code_edit.select_all()


## Keeps the field to what a code can hold, and takes the code out of an
## invite link pasted whole.
func _on_code_typed(text: String) -> void:
	var code: String = RoomCode.from_text(text)
	if code != text:
		var before_caret: String = RoomCode.from_text(text.left(_code_edit.caret_column))
		_code_edit.text = code
		_code_edit.caret_column = before_caret.length()


## What is pasted takes the place of what was there: it is a whole code.
func _on_pasted(text: String) -> void:
	if _code_edit.has_focus() and _code_edit.editable:
		_code_edit.text = RoomCode.from_text(text)
		_code_edit.caret_column = _code_edit.text.length()


func _on_copy_pressed() -> void:
	rooms.page.copy(rooms.page.room_link(rooms.code), _on_copied)


func _on_copied(worked: bool) -> void:
	_message = "" if worked else RoomTexts.COPY_FAILED
	if worked:
		if _copied != null:
			_copied.kill()
		_copy_button.text = RoomTexts.COPIED
		_copied = create_tween()
		_copied.tween_interval(copied_seconds)
		_copied.tween_callback(_copy_button.set_text.bind(RoomTexts.COPY))
	changed.emit()


func _on_room_changed(state: int, code: String) -> void:
	if state != RoomService.State.IDLE:
		var is_changed: bool = not _code_before.is_empty() and code != _code_before
		_message = RoomTexts.CODE_CHANGED if is_changed else ""
	var is_asking_again: bool = state == RoomService.State.OPENING and NetManager.is_online()
	_code_before = code if is_asking_again else ""
	changed.emit()
	_keep_focus()
	_go_on_typing(state)
	if state == RoomService.State.IDLE and rooms.problem != RoomService.Problem.NONE:
		failed.emit()
