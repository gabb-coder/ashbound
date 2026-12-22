class_name LobbyMenu
extends CanvasLayer
## Menu for hosting, joining and leaving a co-op session. Esc opens and
## closes it, and so does a click beside the panel. While it is open the
## game keeps running but ignores gameplay input (GameState.menu_open).
##
## It only drives NetManager and shows what the session signals report,
## plus one switch for the player's own display: arcade hit feedback.

const STATUS_SOLO: String = "Playing solo"
const STATUS_HOSTING: String = "Hosting on port %d  -  %d / %d players"
const STATUS_CONNECTING: String = "Connecting to %s:%d ..."
const STATUS_CONNECTED: String = "Connected to %s:%d  -  %d / %d players"
const MESSAGE_HOST_FAILED: String = "Could not host on port %d. It may already be in use."
const MESSAGE_JOIN_FAILED: String = "Could not start connecting to %s:%d."
const MESSAGE_NO_ADDRESS: String = "Enter the host's address first."
const MESSAGE_CONNECTION_FAILED: String = "Could not connect to %s:%d."
const MESSAGE_HOST_DISCONNECTED: String = "The host ended the session."
const LEAVE_TEXT: String = "LEAVE SESSION"
const CANCEL_TEXT: String = "CANCEL"
const BACKDROP_AMOUNT: StringName = &"amount"
const ARCADE_TEXT: String = "ARCADE HIT FEEDBACK  -  %s"
const ON_TEXT: String = "ON"
const OFF_TEXT: String = "OFF"
const BROWSER_TAGLINE: String = "SOLO IN THE BROWSER  //  CO-OP IN THE DESKTOP GAME"
const BROWSER_HINT: String = "ESC opens this menu  //  crouch with C: CTRL + W can close the tab"

## Whether the menu is showing when the game starts.
@export var open_on_start: bool = true
## Whether this is the browser build, which can only be played solo: a browser
## cannot open the connection a session needs.
@export var in_browser: bool = OS.has_feature("web")
## How long the menu takes to slide and fade in when it opens.
@export var intro_seconds: float = 0.35
## How far to the left the menu starts its slide from, in pixels.
@export var intro_slide: float = 56.0

## The address and port of the session being hosted, joined or attempted.
var _session_address: String = ""
var _session_port: int = 0
## Outcome of the last action that went wrong; empty when nothing did.
var _message: String = ""
var _intro: Tween

@onready var _backdrop: ColorRect = %Backdrop
@onready var _content: Control = %Content
@onready var _status_label: Label = %Status
@onready var _message_label: Label = %Message
@onready var _address_edit: LineEdit = %Address
@onready var _port_spin: SpinBox = %Port
@onready var _host_button: Button = %Host
@onready var _join_button: Button = %Join
@onready var _leave_button: Button = %Leave
@onready var _close_button: Button = %Close
@onready var _arcade_switch: CheckButton = %ArcadeFeedback


func _ready() -> void:
	_address_edit.text = NetManager.default_address
	_port_spin.value = NetManager.default_port
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	_host_button.pressed.connect(_on_host_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_leave_button.pressed.connect(NetManager.leave_game)
	_close_button.pressed.connect(set_open.bind(false))
	_arcade_switch.button_pressed = GameState.arcade_feedback
	_arcade_switch.toggled.connect(_on_arcade_toggled)
	_on_arcade_toggled(GameState.arcade_feedback)
	EventBus.session_started.connect(_refresh)
	EventBus.session_ended.connect(_on_session_ended)
	EventBus.player_joined.connect(_refresh.unbind(1))
	EventBus.player_left.connect(_refresh.unbind(1))
	if in_browser:
		_fit_to_browser()
	set_open(open_on_start)


func _exit_tree() -> void:
	GameState.menu_open = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		# A browser does not give the mouse back on a key, so Esc only opens it.
		set_open(in_browser or not visible)
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return visible


func set_open(open: bool) -> void:
	visible = open
	GameState.menu_open = open
	if open:
		_refresh()
		_close_button.grab_focus()
		_play_intro()


## Leaves out what only a session needs, and opens the menu when the browser
## takes the mouse away.
func _fit_to_browser() -> void:
	for control: Control in [
		%AddressRow, %PortRow, _host_button, _join_button, _leave_button, %Roster
	]:
		control.hide()
	(%Tagline as Label).text = BROWSER_TAGLINE
	(%Hint as Label).text = BROWSER_HINT
	var pointer: BrowserPointer = BrowserPointer.new()
	pointer.mouse_lost.connect(set_open.bind(true))
	add_child(pointer)


## Slides the menu in from the left while the backdrop blurs and darkens.
func _play_intro() -> void:
	if _intro != null:
		_intro.kill()
	_content.modulate.a = 0.0
	_content.position.x = -intro_slide
	_set_backdrop_amount(0.0)
	_intro = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_intro.tween_property(_content, ^"modulate:a", 1.0, intro_seconds)
	_intro.tween_property(_content, ^"position:x", 0.0, intro_seconds)
	_intro.tween_method(_set_backdrop_amount, 0.0, 1.0, intro_seconds)


func _set_backdrop_amount(amount: float) -> void:
	var backdrop_material: ShaderMaterial = _backdrop.material as ShaderMaterial
	if backdrop_material != null:
		backdrop_material.set_shader_parameter(BACKDROP_AMOUNT, amount)


func _on_backdrop_gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		set_open(false)


func _on_arcade_toggled(on: bool) -> void:
	GameState.arcade_feedback = on
	_arcade_switch.text = ARCADE_TEXT % (ON_TEXT if on else OFF_TEXT)


func _on_host_pressed() -> void:
	_session_port = int(_port_spin.value)
	var error: Error = NetManager.host_game(_session_port)
	_message = "" if error == OK else MESSAGE_HOST_FAILED % _session_port
	_refresh()


func _on_join_pressed() -> void:
	_session_address = _address_edit.text.strip_edges()
	_session_port = int(_port_spin.value)
	if _session_address.is_empty():
		_message = MESSAGE_NO_ADDRESS
	else:
		var error: Error = NetManager.join_game(_session_address, _session_port)
		_message = "" if error == OK else MESSAGE_JOIN_FAILED % [_session_address, _session_port]
	_refresh()


## A session that ends without the player asking brings the menu back up, so
## the reason is seen.
func _on_session_ended(reason: StringName) -> void:
	match reason:
		NetManager.END_CONNECTION_FAILED:
			_message = MESSAGE_CONNECTION_FAILED % [_session_address, _session_port]
		NetManager.END_HOST_DISCONNECTED:
			_message = MESSAGE_HOST_DISCONNECTED
		_:
			_message = ""
	if reason != NetManager.END_LEFT:
		set_open(true)
	_refresh()


func _is_connecting() -> bool:
	return (
		NetManager.is_online()
		and not NetManager.is_host()
		and not NetManager.is_connected_to_host()
	)


func _refresh() -> void:
	var online: bool = NetManager.is_online()
	_status_label.text = _status_text()
	_message_label.text = _message
	_address_edit.editable = not online
	_port_spin.editable = not online
	_host_button.disabled = online
	_join_button.disabled = online
	_leave_button.disabled = not online
	_leave_button.text = CANCEL_TEXT if _is_connecting() else LEAVE_TEXT


func _status_text() -> String:
	var players: int = GameState.player_count()
	if not NetManager.is_online():
		return STATUS_SOLO
	if NetManager.is_host():
		return STATUS_HOSTING % [_session_port, players, GameState.MAX_PLAYERS]
	if _is_connecting():
		return STATUS_CONNECTING % [_session_address, _session_port]
	return STATUS_CONNECTED % [_session_address, _session_port, players, GameState.MAX_PLAYERS]
