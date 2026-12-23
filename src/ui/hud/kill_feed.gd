class_name HudKillFeed
extends Control
## Announces kills: a line in the corner list for everyone's and, when the
## player has arcade feedback on (GameState.arcade_feedback), a banner under
## the crosshair for their own. What falls without anyone's doing is not a kill.

const BANNER_TEXT: String = "TARGET DOWN"
## A line names the killer, then the victim by its display name.
const OWN_LINE_FORMAT: String = "YOU  ›  %s"
const OTHER_LINE_FORMAT: String = "%s  ›  %s"
## The victim's name when this peer does not know the target.
const UNKNOWN_VICTIM: String = "TARGET"
## The killer of what nobody killed.
const NOBODY: int = 0

@export var own_color: Color = UiPalette.EMBER
@export var other_color: Color = UiPalette.BONE
## How long the banner stays before it starts to fade.
@export var banner_hold_seconds: float = 0.9
@export var banner_fade_seconds: float = 0.35
## Scale the banner starts from as it snaps into place.
@export var banner_pop_scale: float = 1.25
@export var banner_pop_seconds: float = 0.12
@export var line_hold_seconds: float = 3.5
@export var line_fade_seconds: float = 0.5
@export var max_lines: int = 4
@export var line_font_size: int = 22
@export var line_font: Font
## Behind each line, so that it reads over a bright sky.
@export var shade_color: Color = Color(UiPalette.SOOT, 0.6)
## How far the shade reaches past a line, px.
@export var shade_margin: Vector2 = Vector2(12.0, 0.0)

var _banner_tween: Tween
var _shade: StyleBoxFlat = StyleBoxFlat.new()

@onready var _banner: Control = %Banner
@onready var _banner_label: Label = %BannerLabel
@onready var _lines: VBoxContainer = %Lines


func _ready() -> void:
	EventBus.enemy_killed.connect(_on_enemy_killed)
	_banner_label.text = BANNER_TEXT
	_shade.bg_color = shade_color
	_shade.content_margin_left = shade_margin.x
	_shade.content_margin_right = shade_margin.x
	_shade.content_margin_top = shade_margin.y
	_shade.content_margin_bottom = shade_margin.y
	_banner.modulate.a = 0.0


func is_showing_banner() -> bool:
	return _banner.modulate.a > 0.0


func get_line_texts() -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	for line: Node in _lines.get_children():
		if line is Label and not line.is_queued_for_deletion():
			texts.append((line as Label).text)
	return texts


func _show_banner() -> void:
	if _banner_tween != null:
		_banner_tween.kill()
	_banner.pivot_offset = _banner.size * 0.5
	_banner.modulate.a = 1.0
	_banner.scale = Vector2.ONE * banner_pop_scale
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, ^"scale", Vector2.ONE, banner_pop_seconds)
	_banner_tween.tween_interval(banner_hold_seconds)
	_banner_tween.tween_property(_banner, ^"modulate:a", 0.0, banner_fade_seconds)


func _add_line(text: String, tint: Color) -> void:
	var line: Label = Label.new()
	line.text = text
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.size_flags_horizontal = Control.SIZE_SHRINK_END
	line.add_theme_stylebox_override(&"normal", _shade)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_override(&"font", line_font)
	line.add_theme_font_size_override(&"font_size", line_font_size)
	line.add_theme_color_override(&"font_color", tint)
	line.add_theme_color_override(&"font_outline_color", UiPalette.OUTLINE)
	line.add_theme_constant_override(&"outline_size", 5)
	_lines.add_child(line)
	var fade: Tween = line.create_tween()
	fade.tween_interval(line_hold_seconds)
	fade.tween_property(line, ^"modulate:a", 0.0, line_fade_seconds)
	fade.tween_callback(line.queue_free)
	var live: Array[Node] = _lines.get_children().filter(
		func(child: Node) -> bool: return not child.is_queued_for_deletion()
	)
	if live.size() > max_lines:
		live[0].queue_free()


## What the feed calls target `enemy_id`.
func _victim_name(enemy_id: int) -> String:
	var target: Damageable = Combat.get_target(enemy_id)
	return target.display_name if target != null else UNKNOWN_VICTIM


func _on_enemy_killed(enemy_id: int, killer_peer_id: int, _world_position: Vector3) -> void:
	if killer_peer_id == NOBODY:
		return
	var victim: String = _victim_name(enemy_id)
	if killer_peer_id == NetManager.local_peer_id():
		if GameState.arcade_feedback:
			_show_banner()
		_add_line(OWN_LINE_FORMAT % victim, own_color)
	else:
		var killer: String = SquadNames.name_of(killer_peer_id)
		_add_line(OTHER_LINE_FORMAT % [killer, victim], other_color)
