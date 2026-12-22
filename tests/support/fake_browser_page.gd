class_name FakeBrowserPage
extends BrowserPage
## Test-only: a page that co-op can run in, though there is no browser.

const ORIGIN: String = "https://game.example"

var is_hidden_now: bool = false
var search: String = ""
var keeps_running: bool = false
## What the page would post on its way out.
var on_leave: Dictionary = {}
## What was put on the clipboard last, unless this browser refuses that.
var copied: String = ""
var refuses_copying: bool = false


func has_hooks() -> bool:
	return true


func is_hidden() -> bool:
	return is_hidden_now


func signal_url() -> String:
	return ORIGIN + SIGNAL_PATH


func room_link(code: String) -> String:
	return ORIGIN + "/" + RoomCode.to_query(code)


func room_in_link() -> String:
	return RoomCode.from_query(search)


func copy(text: String, done: Callable) -> void:
	if not refuses_copying:
		copied = text
	done.call(not refuses_copying)


func keep_running(on: bool) -> void:
	keeps_running = on


func send_on_leave(body: Dictionary) -> void:
	on_leave = body
