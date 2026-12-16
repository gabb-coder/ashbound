extends CanvasLayer
## Heads-up display for the local player: crosshair and ammo count.

const AMMO_FORMAT: String = "%d / %d"
const RELOADING_SUFFIX: String = "  reloading"

var _ammo_text: String = ""
var _is_reloading: bool = false

@onready var _ammo_label: Label = $AmmoLabel


func _ready() -> void:
	EventBus.local_ammo_changed.connect(_on_local_ammo_changed)
	EventBus.local_reload_changed.connect(_on_local_reload_changed)
	_refresh()


func _on_local_ammo_changed(in_magazine: int, in_reserve: int) -> void:
	_ammo_text = AMMO_FORMAT % [in_magazine, in_reserve]
	_refresh()


func _on_local_reload_changed(is_reloading: bool) -> void:
	_is_reloading = is_reloading
	_refresh()


func _refresh() -> void:
	_ammo_label.text = _ammo_text + (RELOADING_SUFFIX if _is_reloading else "")
