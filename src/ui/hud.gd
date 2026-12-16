extends CanvasLayer
## Heads-up display for the local player. Each part is its own node and
## listens to EventBus for what it shows; this node only fades the whole
## display out while a menu covers the game.

@export var fade_seconds: float = 0.2

var _fade: Tween

@onready var _root: Control = %Root
@onready var _crosshair: HudCrosshair = %Crosshair


func _ready() -> void:
	EventBus.menu_visibility_changed.connect(_on_menu_visibility_changed)
	_root.modulate.a = 0.0 if GameState.menu_open else 1.0


func is_showing_hitmarker() -> bool:
	return _crosshair.is_showing_hitmarker()


## Whether the display is shown, or on its way to being shown.
func is_shown() -> bool:
	return not GameState.menu_open


func _on_menu_visibility_changed(is_open: bool) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_root, ^"modulate:a", 0.0 if is_open else 1.0, fade_seconds)
