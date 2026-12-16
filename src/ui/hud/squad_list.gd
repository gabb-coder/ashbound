class_name HudSquadList
extends Control
## List of the players in the session: a colour bar and name for each, with
## tags for this peer and the host, and how far away the others are.

const HEADER_SOLO: String = "SOLO"
const HEADER_FORMAT: String = "SQUAD  %d / %d"
const TAG_YOU: String = "YOU"
const TAG_HOST: String = "HOST"
const DISTANCE_FORMAT: String = "%d M"
const HOST_PEER_ID: int = MultiplayerPeer.TARGET_PEER_SERVER

@export var font: Font
@export var header_font: Font
@export var color: Color = UiPalette.BONE
@export var dim_color: Color = UiPalette.ASH
@export var plate_color: Color = UiPalette.SOOT
@export var outline_color: Color = UiPalette.OUTLINE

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
## How often the distances are refreshed, in seconds.
@export var refresh_seconds: float = 0.25

var _since_refresh: float = 0.0


func _ready() -> void:
	EventBus.player_joined.connect(_on_roster_changed)
	EventBus.player_left.connect(_on_roster_changed)


func _process(delta: float) -> void:
	_since_refresh += delta
	if _since_refresh >= refresh_seconds:
		_since_refresh = 0.0
		queue_redraw()


## The players to list, in roster order. Playing solo, just this peer.
func get_listed_peers() -> Array[int]:
	var peers: Array[int] = GameState.get_player_ids()
	if peers.is_empty():
		peers.append(NetManager.local_peer_id())
	return peers


func get_header() -> String:
	if not NetManager.is_online():
		return HEADER_SOLO
	return HEADER_FORMAT % [GameState.player_count(), GameState.MAX_PLAYERS]


## The tag shown beside a player's name: this peer, the host, or neither.
func get_tag(peer_id: int) -> String:
	if peer_id == NetManager.local_peer_id():
		return TAG_YOU
	return TAG_HOST if peer_id == HOST_PEER_ID else ""


## Distance to another player in whole metres, or -1 when it is not known.
func get_distance(peer_id: int) -> int:
	var local_id: int = NetManager.local_peer_id()
	if peer_id == local_id:
		return -1
	if not GameState.has_player_position(peer_id) or not GameState.has_player_position(local_id):
		return -1
	var own: Vector3 = GameState.get_player_position(local_id)
	return roundi(own.distance_to(GameState.get_player_position(peer_id)))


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
	var tag: String = get_tag(peer_id)
	_draw_text(header_font, Vector2(tag_inset, baseline - 2.0), tag, tag_font_size, slot_color)
	var distance: int = get_distance(peer_id)
	if distance >= 0:
		var x: float = tag_inset + (64.0 if not tag.is_empty() else 0.0)
		_draw_text(
			header_font, Vector2(x, baseline - 2.0), DISTANCE_FORMAT % distance, tag_font_size, dim_color
		)


func _draw_text(text_font: Font, at: Vector2, text: String, font_size: int, tint: Color) -> void:
	if text.is_empty():
		return
	draw_string_outline(text_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 4, outline_color)
	draw_string(text_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, tint)


func _on_roster_changed(_peer_id: int) -> void:
	queue_redraw()
