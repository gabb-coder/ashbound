class_name HudAmmoPanel
extends Control
## Ammo read-out for the local player's weapon: rounds in the magazine in
## large numerals, the reserve beside it, one bar segment per round, and a
## bar that fills while reloading.

const STATE_RELOADING: String = "RELOADING"
const STATE_LOW: String = "LOW AMMO"
const STATE_EMPTY: String = "EMPTY"

@export_group("Plate")
@export var plate_color: Color = UiPalette.SOOT
@export var accent_color: Color = UiPalette.EMBER
## How far the plate's left edge leans, in pixels.
@export var plate_slant: float = 36.0
@export var accent_width: float = 4.0

@export_group("Rounds")
@export var round_color: Color = UiPalette.BONE
@export var spent_color: Color = Color(1.0, 1.0, 1.0, 0.14)
@export var low_color: Color = UiPalette.DANGER
@export var reload_color: Color = UiPalette.EMBER
## Share of the magazine at or below which the count is shown as low.
@export_range(0.0, 1.0) var low_ammo_ratio: float = 0.25
@export var bar_margin_left: float = 52.0
@export var bar_margin_right: float = 20.0
@export var bar_margin_bottom: float = 14.0
@export var bar_height: float = 6.0
@export var bar_gap: float = 2.0
## How fast the numerals pulse when the magazine is empty, in cycles a second.
@export var empty_pulse_hz: float = 2.0
@export_range(0.0, 1.0) var empty_pulse_depth: float = 0.6

var _in_magazine: int = 0
var _magazine_size: int = 0
var _reload_seconds: float = 0.0
var _reload_elapsed: float = 0.0
var _is_reloading: bool = false
var _has_ammo: bool = false

@onready var _magazine: Label = %Magazine
@onready var _reserve: Label = %Reserve
@onready var _weapon_name: Label = %WeaponName
@onready var _state: Label = %State


func _ready() -> void:
	EventBus.local_weapon_changed.connect(_on_local_weapon_changed)
	EventBus.local_ammo_changed.connect(_on_local_ammo_changed)
	EventBus.local_reload_changed.connect(_on_local_reload_changed)
	_magazine.text = ""
	_reserve.text = ""
	_weapon_name.text = ""
	_refresh()


func _process(delta: float) -> void:
	if _is_reloading:
		_reload_elapsed += delta
		queue_redraw()
	_magazine.modulate.a = _numeral_alpha()


## Share of the reload that has passed, from 0 to 1. Zero when not reloading.
func get_reload_progress() -> float:
	if not _is_reloading or _reload_seconds <= 0.0:
		return 0.0
	return clampf(_reload_elapsed / _reload_seconds, 0.0, 1.0)


func is_low() -> bool:
	return _has_ammo and _in_magazine <= int(_magazine_size * low_ammo_ratio)


func _draw() -> void:
	var clear: Color = Color(plate_color, 0.0)
	draw_polygon(
		PackedVector2Array(
			[Vector2(plate_slant, 0.0), Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]
		),
		PackedColorArray([clear, plate_color, plate_color, clear])
	)
	draw_rect(Rect2(size.x - accent_width, 0.0, accent_width, size.y), accent_color)
	if _magazine_size > 0:
		_draw_rounds()


func _draw_rounds() -> void:
	var left: float = bar_margin_left
	var width: float = size.x - bar_margin_right - left
	var top: float = size.y - bar_margin_bottom - bar_height
	var step: float = width / _magazine_size
	var filled: Color = low_color if is_low() else round_color
	for index: int in _magazine_size:
		var segment: Rect2 = Rect2(left + index * step, top, step - bar_gap, bar_height)
		draw_rect(segment, filled if index < _in_magazine else spent_color)
	if _is_reloading:
		draw_rect(Rect2(left, top, width * get_reload_progress(), bar_height), reload_color)


func _numeral_alpha() -> float:
	if not _has_ammo or _in_magazine > 0 or _is_reloading:
		return 1.0
	var wave: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU * empty_pulse_hz)
	return 1.0 - empty_pulse_depth * wave


func _refresh() -> void:
	var state: String = ""
	if _is_reloading:
		state = STATE_RELOADING
	elif _has_ammo and _in_magazine == 0:
		state = STATE_EMPTY
	elif is_low():
		state = STATE_LOW
	_state.text = state
	_state.modulate = reload_color if _is_reloading else low_color
	_magazine.self_modulate = low_color if is_low() and not _is_reloading else round_color
	queue_redraw()


func _on_local_weapon_changed(
	display_name: String, magazine_size: int, reload_seconds: float
) -> void:
	_weapon_name.text = display_name.to_upper()
	_magazine_size = magazine_size
	_reload_seconds = reload_seconds
	_refresh()


func _on_local_ammo_changed(in_magazine: int, in_reserve: int) -> void:
	_has_ammo = true
	_in_magazine = in_magazine
	_magazine_size = maxi(_magazine_size, in_magazine)
	_magazine.text = str(in_magazine)
	_reserve.text = str(in_reserve)
	_refresh()


func _on_local_reload_changed(is_reloading: bool) -> void:
	_is_reloading = is_reloading
	_reload_elapsed = 0.0
	_refresh()
