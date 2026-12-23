class_name BrowserPointer
extends Node
## Keeps the menu and the mouse together in the browser build. There the
## browser itself frees the mouse on Esc or when the page loses focus, and the
## game may not see the key. It can also refuse to hand the mouse back for a
## second or so after that, until the player clicks again.

## The browser took the mouse away from a game that was holding it.
signal mouse_lost

var _held: bool = false
var _document: JavaScriptObject
## Kept here because the browser's side holds no reference of its own.
var _on_change: JavaScriptObject


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	_document = JavaScriptBridge.get_interface("document")
	_on_change = JavaScriptBridge.create_callback(_on_pointer_lock_change)
	_document.addEventListener("pointerlockchange", _on_change)
	# A scene put in place while playing finds the mouse held already.
	_held = _document.pointerLockElement != null


func _exit_tree() -> void:
	if _document != null:
		_document.removeEventListener("pointerlockchange", _on_change)


## A click in a game that should be holding the mouse but is not asks for it.
func _input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and wants_mouse():
		# Setting the mode it already has would do nothing.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func wants_mouse() -> bool:
	return not _held and not GameState.menu_open


## The browser now holds the mouse for the game, or no longer does.
func set_held(held: bool) -> void:
	var lost: bool = _held and not held
	_held = held
	if lost and not GameState.menu_open:
		mouse_lost.emit()


func _on_pointer_lock_change(_event: Array) -> void:
	set_held(_document.pointerLockElement != null)
	# The browser takes a moment to hand the mouse over, and a menu that
	# opened in that moment needs it back.
	if _held and GameState.menu_open:
		_document.exitPointerLock()
