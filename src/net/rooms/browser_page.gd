class_name BrowserPage
extends Node
## The web page the browser build runs in: its address, whether it is on
## show, and the hooks that a session in a browser depends on
## (tools/web/page_hooks.js). On the desktop there is no page, and nothing
## here does anything.

## The player pasted `text`. A text field does not get it by itself here: the
## page keeps the key from the engine, which would put in what was on the
## clipboard the time before.
signal pasted(text: String)

const HOOKS: String = "ashboundPage"
## The version of the hooks this was written for.
const HOOKS_VERSION: int = 1
const SIGNAL_PATH: String = "/api/signal"
const VISIBILITY_CHANGE: String = "visibilitychange"
const PASTE: String = "paste"

var _navigator: JavaScriptObject
var _document: JavaScriptObject
var _location: JavaScriptObject
var _hooks: JavaScriptObject
## Kept here because the browser's side holds no reference of its own.
var _on_change: JavaScriptObject
var _on_paste: JavaScriptObject
var _on_copied: JavaScriptObject
var _on_copy_refused: JavaScriptObject
## Told how the last copy went.
var _copy_done: Callable


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	_navigator = JavaScriptBridge.get_interface("navigator")
	_document = JavaScriptBridge.get_interface("document")
	_location = JavaScriptBridge.get_interface("location")
	_hooks = JavaScriptBridge.get_interface(HOOKS)
	_on_change = JavaScriptBridge.create_callback(_on_visibility_change)
	_document.addEventListener(VISIBILITY_CHANGE, _on_change)
	_on_paste = JavaScriptBridge.create_callback(_tell_pasted)
	_document.addEventListener(PASTE, _on_paste)
	_on_copied = JavaScriptBridge.create_callback(_tell_copy_done.bind(true))
	_on_copy_refused = JavaScriptBridge.create_callback(_tell_copy_done.bind(false))
	if not has_hooks():
		push_warning("The page has no usable hooks: co-op is not available")


func _exit_tree() -> void:
	if _document != null:
		_document.removeEventListener(VISIBILITY_CHANGE, _on_change)
		_document.removeEventListener(PASTE, _on_paste)


## Whether the page is one a session can run in. Without the hooks a hidden
## host would freeze the game for everyone.
func has_hooks() -> bool:
	return _hooks != null and _hooks.version == HOOKS_VERSION


func is_hidden() -> bool:
	return _document != null and str(_document.visibilityState) == "hidden"


func signal_url() -> String:
	return "" if _location == null else str(_location.origin) + SIGNAL_PATH


## The address that opens the game with `code` filled in.
func room_link(code: String) -> String:
	if _location == null:
		return ""
	return str(_location.origin) + str(_location.pathname) + RoomCode.to_query(code)


## The code the page was opened with, empty for none.
func room_in_link() -> String:
	return "" if _location == null else RoomCode.from_query(str(_location.search))


## Puts `text` on the player's clipboard. `done` is then called with whether
## the browser let it, which it may not.
func copy(text: String, done: Callable) -> void:
	_copy_done = done
	# Browsers have no clipboard for a page that did not come over HTTPS.
	var clipboard: JavaScriptObject = null if _navigator == null else _navigator.clipboard
	if clipboard == null:
		done.call(false)
	else:
		clipboard.writeText(text).then(_on_copied, _on_copy_refused)


## Whether the game goes on running while the page is hidden. Otherwise the
## browser stops it, which for a solo player is a pause.
func keep_running(on: bool) -> void:
	if _hooks != null:
		_hooks.keepRunning(on)


## Posts `body` to the signalling service when the page is closed; an empty
## one cancels that.
func send_on_leave(body: Dictionary) -> void:
	if _hooks != null:
		_hooks.sendOnLeave(SIGNAL_PATH, "" if body.is_empty() else JSON.stringify(body))


func _tell_pasted(event: Array) -> void:
	pasted.emit(str(event[0].clipboardData.getData("text")))


func _tell_copy_done(_event: Array, worked: bool) -> void:
	if _copy_done.is_valid():
		_copy_done.call(worked)


## Drawing for nobody would leave a hidden host too little time to run the
## session.
func _on_visibility_change(_event: Array) -> void:
	RenderingServer.render_loop_enabled = not is_hidden()
