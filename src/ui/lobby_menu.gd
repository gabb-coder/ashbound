class_name LobbyMenu
extends CanvasLayer
## Menu for hosting, joining and leaving a co-op session. Esc opens and
## closes it, and so does a click beside the panel. While it is open the
## game keeps running but ignores gameplay input (GameState.menu_open).
##
## How a session is started depends on the build: by address on the desktop
## (AddressEntry), by room code in the browser (RoomEntry). The menu shows
## what that reports. Above it the player chooses what is played, the story or
## free roam (WorldEntry), and beside it there is one switch for their own
## display: arcade hit feedback.

const STATUS_SOLO: String = "Playing solo"
const STATUS_HOSTING: String = "Hosting on port %d  -  %d / %d players"
const STATUS_CONNECTING: String = "Connecting to %s:%d ..."
const STATUS_CONNECTED: String = "Connected to %s:%d  -  %d / %d players"
const MESSAGE_HOST_FAILED: String = "Could not host on port %d. It may already be in use."
const MESSAGE_JOIN_FAILED: String = "Could not start connecting to %s:%d."
const MESSAGE_NO_ADDRESS: String = "Enter the host's address first."
const MESSAGE_CONNECTION_FAILED: String = "Could not connect to %s:%d."
const MESSAGE_HOST_DISCONNECTED: String = "The host ended the session."
const MESSAGE_OTHER_VERSION: String = (
	"You and the host have different versions of the game. Get the same one, then join again."
)
const LEAVE_TEXT: String = "LEAVE SESSION"
const CANCEL_TEXT: String = "CANCEL"
const BACKDROP_AMOUNT: StringName = &"amount"
const ARCADE_TEXT: String = "ARCADE HIT FEEDBACK  -  %s"
const ON_TEXT: String = "ON"
const OFF_TEXT: String = "OFF"
## The menu there is, for is_open_in().
const GROUP: StringName = &"lobby_menu"
## Only a preview build has this, so it goes by its path.
const TRY_OUT: String = "res://src/tryout/try_out.gd"
const BROWSER_HINT: String = "ESC opens this menu  //  crouch with C: CTRL + W can close the tab"

## Whether the menu is showing when the game starts. After a story has been
## started or gone back to it is not, whatever this says.
@export var open_on_start: bool = true
## Whether this is the browser build: sessions go by room code there, and the
## browser has its own say about Esc and the mouse.
@export var in_browser: bool = OS.has_feature("web")
## How long the menu takes to slide and fade in when it opens.
@export var intro_seconds: float = 0.35
## How far to the left the menu starts its slide from, in pixels.
@export var intro_slide: float = 56.0

## The way sessions are started in this build.
var _entry: SessionEntry
var _intro: Tween

@onready var _world: WorldEntry = %WorldEntry
@onready var _backdrop: ColorRect = %Backdrop
@onready var _content: Control = %Content
@onready var _status_label: Label = %Status
@onready var _message_label: Label = %Message
@onready var _host_button: Button = %Host
@onready var _join_button: Button = %Join
@onready var _leave_button: Button = %Leave
@onready var _close_button: Button = %Close
@onready var _arcade_switch: CheckButton = %ArcadeFeedback
@onready var _try_outs: Control = %TryOuts


func _ready() -> void:
	add_to_group(GROUP)
	_entry = %RoomEntry if in_browser else %AddressEntry
	_entry.begin()
	_entry.changed.connect(_refresh)
	_entry.failed.connect(_on_entry_failed)
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	_host_button.pressed.connect(_on_host_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_leave_button.pressed.connect(_on_leave_pressed)
	_close_button.pressed.connect(set_open.bind(false))
	_arcade_switch.button_pressed = GameState.arcade_feedback
	_arcade_switch.toggled.connect(_on_arcade_toggled)
	_on_arcade_toggled(GameState.arcade_feedback)
	_world.kept.connect(set_open.bind(false))
	EventBus.menu_requested.connect(set_open.bind(true))
	EventBus.world_kind_changed.connect(_refresh.unbind(1))
	EventBus.story_step_changed.connect(_refresh.unbind(2))
	EventBus.session_started.connect(_refresh)
	EventBus.session_ended.connect(_on_session_ended)
	EventBus.player_joined.connect(_refresh.unbind(1))
	EventBus.player_left.connect(_refresh.unbind(1))
	if ResourceLoader.exists(TRY_OUT):
		(load(TRY_OUT) as GDScript).call(&"offer_in", _try_outs, _world.may_leave)
	if in_browser:
		_fit_to_browser()
	set_open(open_on_start and not Story.menu_starts_closed)
	Story.menu_starts_closed = false
	if is_open() and not Story.is_active() and _entry.first_control() == null:
		# Nothing has been played yet that RESUME could go back to.
		_world.offer_story()


func _exit_tree() -> void:
	GameState.menu_open = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		# A browser does not give the mouse back on a key, so Esc only opens it.
		set_open(in_browser or not visible)
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return visible


## Whether the menu of the scene `tree` shows is open, for whatever else sets
## GameState.menu_open.
static func is_open_in(tree: SceneTree) -> bool:
	return tree.get_nodes_in_group(GROUP).any(func(menu: LobbyMenu) -> bool: return menu.is_open())


func set_open(open: bool) -> void:
	visible = open
	GameState.menu_open = open
	_world.forget_press()
	if open:
		_refresh()
		var first: Control = _entry.first_control()
		(first if first != null else _close_button).grab_focus()
		_play_intro()


## Opens the menu when the browser takes the mouse away.
func _fit_to_browser() -> void:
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
	_entry.host()
	_refresh()


func _on_join_pressed() -> void:
	if _world.may_leave(_join_button):
		_entry.join()
	_refresh()


func _on_leave_pressed() -> void:
	_entry.leave()
	_refresh()


## A session that ends without the player asking brings the menu back up, so
## the reason is seen.
func _on_session_ended(reason: StringName) -> void:
	_entry.take_session_end(reason)
	if reason != NetManager.END_LEFT:
		set_open(true)
	_refresh()


## So does a try that comes to nothing after the player went back to playing.
func _on_entry_failed() -> void:
	if not is_open():
		set_open(true)


func _refresh() -> void:
	var busy: bool = _entry.is_busy()
	_status_label.text = _entry.status_text()
	_message_label.text = _entry.message()
	_host_button.disabled = busy
	_join_button.disabled = busy
	_leave_button.disabled = not busy
	_leave_button.text = CANCEL_TEXT if _entry.is_connecting() else _entry.leave_text()
	_try_outs.visible = not busy
	_entry.refresh()
	_world.refresh(busy)
