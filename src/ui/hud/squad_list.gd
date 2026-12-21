class_name HudSquadList
extends Control
## List of the players in the session: a colour bar and name for each, with
## tags for this peer and the host, how far away the others are, and which of
## them are down (with their bleed-out clock) or dead.

const HEADER_SOLO: String = "SOLO"
const HEADER_FORMAT: String = "SQUAD  %d / %d"
const DISTANCE_FORMAT: String = "%d M"
const DOWN_FORMAT: String = "DOWN %s"
const DEAD_TEXT: String = "DEAD"

@export var font: Font
@export var header_font: Font
@export var color: Color = UiPalette.BONE
@export var dim_color: Color = UiPalette.ASH
@export var plate_color: Color = UiPalette.SOOT
@export var outline_color: Color = UiPalette.OUTLINE
@export var status_color: Color = UiPalette.DANGER

@export_group("Layout")
@export var header_font_size: int = 20
@export var name_font_size: int = 28
@export var tag_font_size: int = 18
@export var header_height: float = 30.0
@export var row_height: float = 40.0
@export var row_gap: float = 6.0
@export var row_width: float = 300.0
@export var bar_width: float = 5.0
@export var text_inset: float = 20.0
@export var tag_inset: float = 76.0
@export var distance_inset: float = 140.0
@export var status_inset: float = 196.0
## How often the distances are refreshed, in seconds.
@export var refresh_seconds: float = 0.25

var _since_refresh: float = 0.0
## Each teammate's PlayerCondition.Kind, and when its timer ends (session
## clock), as the host last announced them.
var _conditions: Dictionary[int, int] = {}
var _timers_end_at: Dictionary[int, float] = {}


func _ready() -> void:
	EventBus.player_joined.connect(_on_roster_changed)
	EventBus.player_left.connect(_on_player_left)
	EventBus.player_condition_changed.connect(_on_player_condition_changed)
	EventBus.session_started.connect(_clear_conditions)
	EventBus.session_ended.connect(_clear_conditions.unbind(1))


func _process(delta: float) -> void:
	_since_refresh += delta
	if _since_refresh >= refresh_seconds:
		_since_refresh = 0.0
		queue_redraw()


func get_listed_peers() -> Array[int]:
	return SquadNames.listed_peers()


func get_header() -> String:
	if not NetManager.is_online():
		return HEADER_SOLO
	return HEADER_FORMAT % [GameState.player_count(), GameState.MAX_PLAYERS]


## Distance to another player in whole metres, or -1 when it is not known.
func get_distance(peer_id: int) -> int:
	var local_id: int = NetManager.local_player_id()
	if peer_id == local_id:
		return -1
	if not GameState.has_player_position(peer_id) or not GameState.has_player_position(local_id):
		return -1
	var own: Vector3 = GameState.get_player_position(local_id)
	return roundi(own.distance_to(GameState.get_player_position(peer_id)))


## "DOWN 0:24" for a downed teammate, "DEAD" for a dead one, otherwise empty.
## The local player's own state is shown by HudDownedOverlay instead.
func get_status(peer_id: int) -> String:
	if peer_id == NetManager.local_player_id():
		return ""
	match _conditions.get(peer_id, PlayerCondition.Kind.ALIVE):
		PlayerCondition.Kind.DOWNED:
			var left: float = _timers_end_at[peer_id] - NetManager.session_time()
			return DOWN_FORMAT % HudDownedOverlay.format_clock(left)
		PlayerCondition.Kind.DEAD:
			return DEAD_TEXT
	return ""


func _draw() -> void:
	_draw_text(header_font, Vector2(0.0, header_font_size), get_header(), header_font_size, dim_color)
	var top: float = header_height
	for peer_id: int in get_listed_peers():
		_draw_row(peer_id, top)
		top += row_height + row_gap


func _draw_row(peer_id: int, top: float) -> void:
	var slot_color: Color = UiPalette.squad_color(SquadNames.slot_of(peer_id))
	draw_polygon(
		PackedVector2Array(
			[
				Vector2(0.0, top),
				Vector2(row_width, top),
				Vector2(row_width, top + row_height),
				Vector2(0.0, top + row_height),
			]
		),
		PackedColorArray([plate_color, Color(plate_color, 0.0), Color(plate_color, 0.0), plate_color])
	)
	draw_rect(Rect2(0.0, top, bar_width, row_height), slot_color)
	var baseline: float = top + row_height * 0.5 + name_font_size * 0.34
	_draw_text(font, Vector2(text_inset, baseline), SquadNames.name_of(peer_id), name_font_size, color)
	var tag: String = SquadNames.tag_of(peer_id)
	_draw_text(header_font, Vector2(tag_inset, baseline - 2.0), tag, tag_font_size, slot_color)
	var distance: int = get_distance(peer_id)
	if distance >= 0:
		var x: float = distance_inset if not tag.is_empty() else tag_inset
		_draw_text(
			header_font, Vector2(x, baseline - 2.0), DISTANCE_FORMAT % distance, tag_font_size, dim_color
		)
	var status: String = get_status(peer_id)
	_draw_text(header_font, Vector2(status_inset, baseline - 2.0), status, tag_font_size, status_color)


func _draw_text(text_font: Font, at: Vector2, text: String, font_size: int, tint: Color) -> void:
	if text.is_empty():
		return
	draw_string_outline(text_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 4, outline_color)
	draw_string(text_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, tint)


func _on_roster_changed(_peer_id: int) -> void:
	queue_redraw()


func _on_player_left(peer_id: int) -> void:
	_conditions.erase(peer_id)
	_timers_end_at.erase(peer_id)
	queue_redraw()


func _on_player_condition_changed(peer_id: int, condition: int, timer_ends_at: float) -> void:
	_conditions[peer_id] = condition
	_timers_end_at[peer_id] = timer_ends_at
	queue_redraw()


func _clear_conditions() -> void:
	_conditions.clear()
	_timers_end_at.clear()
	queue_redraw()
