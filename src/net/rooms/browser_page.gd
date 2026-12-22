class_name BrowserPage
extends Node
## The web page the browser build runs in: its address, whether it is on
## show, and the hooks that a session in a browser depends on
## (tools/web/page_hooks.js). On the desktop there is no page, and nothing
## here does anything.

const HOOKS: String = "ashboundPage"
## The version of the hooks this was written for.
const HOOKS_VERSION: int = 1
const SIGNAL_PATH: String = "/api/signal"
const VISIBILITY_CHANGE: String = "visibilitychange"

var _document: JavaScriptObject
var _location: JavaScriptObject
var _hooks: JavaScriptObject
## Kept here because the browser's side holds no reference of its own.
var _on_change: JavaScriptObject


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	_document = JavaScriptBridge.get_interface("document")
	_location = JavaScriptBridge.get_interface("location")
	_hooks = JavaScriptBridge.get_interface(HOOKS)
	_on_change = JavaScriptBridge.create_callback(_on_visibility_change)
	_document.addEventListener(VISIBILITY_CHANGE, _on_change)
	if not has_hooks():
		push_warning("The page has no usable hooks: co-op is not available")


func _exit_tree() -> void:
	if _document != null:
		_document.removeEventListener(VISIBILITY_CHANGE, _on_change)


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


## Drawing for nobody would leave a hidden host too little time to run the
## session.
func _on_visibility_change(_event: Array) -> void:
	RenderingServer.render_loop_enabled = not is_hidden()
