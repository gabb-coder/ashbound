class_name HudHealthPanel
extends Control
## The local player's health: a bar on a plate in the lower left, turning to
## the danger colour when little is left. A pale trail shows what the last
## blow took and drains into the bar after it, so the size of a hit reads at
## a glance. The host decides health; this only shows what it announced for
## the local player (NetManager.local_player_id()). Every player starts at
## full health, so the bar starts full; the number waits for the host.

const LABEL_TEXT: String = "HEALTH"
## The trail counts as drained this close to the bar, share of max health.
const TRAIL_SETTLED: float = 0.001

@export var font: Font
@export var label_font: Font

@export_group("Plate")
@export var plate_color: Color = UiPalette.SOOT
@export var accent_color: Color = UiPalette.EMBER
## How far the plate's right edge leans, in pixels.
@export var plate_slant: float = 36.0
@export var accent_width: float = 4.0
@export var label_color: Color = UiPalette.ASH
@export var outline_color: Color = UiPalette.OUTLINE

@export_group("Bar")
@export var bar_color: Color = UiPalette.BONE
@export var danger_color: Color = UiPalette.DANGER
@export var trail_color: Color = UiPalette.EMBER_HOT
@export var empty_color: Color = Color(1.0, 1.0, 1.0, 0.14)
## Share of max health below which the bar shows danger.
@export_range(0.0, 1.0) var danger_ratio: float = 0.3
## How long the trail stays where the blow left it before it drains, s.
@export var trail_hold_seconds: float = 0.35
## How fast the trail drains into the bar, 1/s: it closes 1 - exp(-rate * dt)
## of the gap each frame, the same at any frame rate.
@export var trail_drain_rate: float = 6.0
@export var bar_margin_left: float = 20.0
@export var bar_margin_right: float = 52.0
@export var bar_margin_bottom: float = 16.0
@export var bar_height: float = 10.0

@export_group("Text")
@export var label_font_size: int = 18
@export var number_font_size: int = 40
## Baseline of the label and the number, from the plate's top, px.
@export var text_baseline: float = 36.0

var _health: float = 1.0
var _max_health: float = 1.0
## Whether the host has announced the local player's health yet.
var _known: bool = false
var _trail_ratio: float = 1.0
var _trail_hold_left: float = 0.0


func _ready() -> void:
	EventBus.player_health_changed.connect(_on_player_health_changed)
	EventBus.session_started.connect(_reset)
	EventBus.session_ended.connect(_reset.unbind(1))
	# What the host said before this HUD existed (offline, from startup).
	var said: PlayerVitals = Combat.player_health.get_vitals(NetManager.local_player_id())
	if said != null:
		_on_player_health_changed(NetManager.local_player_id(), said.health, said.max_health)


func _process(delta: float) -> void:
	var ratio: float = get_ratio()
	if _trail_ratio <= ratio:
		return
	_trail_hold_left -= delta
	if _trail_hold_left > 0.0:
		return
	# Only the part of this frame after the hold ran out drains.
	var draining: float = minf(delta, -_trail_hold_left)
	_trail_hold_left = 0.0
	_trail_ratio = lerpf(_trail_ratio, ratio, 1.0 - exp(-trail_drain_rate * draining))
	if _trail_ratio - ratio < TRAIL_SETTLED:
		_trail_ratio = ratio
	queue_redraw()


func get_health() -> float:
	return _health


func get_max_health() -> float:
	return _max_health


## Share of max health left, 0 to 1.
func get_ratio() -> float:
	return clampf(_health / _max_health, 0.0, 1.0) if _max_health > 0.0 else 0.0


## Where the trail of the last blow reaches, share of max health.
func get_trail_ratio() -> float:
	return _trail_ratio


func is_danger() -> bool:
	return get_ratio() < danger_ratio


func get_bar_color() -> Color:
	return danger_color if is_danger() else bar_color


## Health as the number shown, hp rounded up; empty until it is known.
func get_number_text() -> String:
	return str(ceili(_health)) if _known else ""


func _draw() -> void:
	var clear: Color = Color(plate_color, 0.0)
	draw_polygon(
		PackedVector2Array(
			[
				Vector2.ZERO,
				Vector2(size.x, 0.0),
				Vector2(size.x - plate_slant, size.y),
				Vector2(0.0, size.y),
			]
		),
		PackedColorArray([plate_color, clear, clear, plate_color])
	)
	draw_rect(Rect2(0.0, 0.0, accent_width, size.y), accent_color)
	var left: float = bar_margin_left
	var width: float = size.x - bar_margin_right - left
	var top: float = size.y - bar_margin_bottom - bar_height
	draw_rect(Rect2(left, top, width, bar_height), empty_color)
	draw_rect(Rect2(left, top, width * _trail_ratio, bar_height), trail_color)
	draw_rect(Rect2(left, top, width * get_ratio(), bar_height), get_bar_color())
	_draw_text(label_font, Vector2(left, text_baseline), LABEL_TEXT, label_font_size, label_color)
	var number: String = get_number_text()
	var number_width: float = font.get_string_size(
		number, HORIZONTAL_ALIGNMENT_LEFT, -1.0, number_font_size
	).x
	var at: Vector2 = Vector2(left + width - number_width, text_baseline)
	_draw_text(font, at, number, number_font_size, get_bar_color())


func _draw_text(text_font: Font, at: Vector2, text: String, font_size: int, tint: Color) -> void:
	draw_string_outline(text_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 4, outline_color)
	draw_string(text_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, tint)


## A new session starts every player at full health.
func _reset() -> void:
	_health = _max_health
	_trail_ratio = 1.0
	queue_redraw()


func _on_player_health_changed(peer_id: int, health: float, max_health: float) -> void:
	if peer_id != NetManager.local_player_id():
		return
	var before: float = get_ratio()
	_health = health
	_max_health = max_health
	_known = true
	var after: float = get_ratio()
	if after < before:
		_trail_ratio = maxf(_trail_ratio, before)
		_trail_hold_left = trail_hold_seconds
	else:
		_trail_ratio = after
	queue_redraw()
