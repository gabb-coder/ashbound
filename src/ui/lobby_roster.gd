class_name LobbyRoster
extends Control
## The session's player slots, drawn as a column of cards: who is in each
## one, and which are still empty.

const HEADER: String = "SQUAD"
const EMPTY_TEXT: String = "EMPTY SLOT"

@export var font: Font
@export var small_font: Font
@export var color: Color = UiPalette.BONE
@export var dim_color: Color = UiPalette.ASH
@export var plate_color: Color = UiPalette.SOOT
@export var empty_plate_color: Color = Color(0.035, 0.035, 0.045, 0.4)

@export_group("Layout")
@export var header_font_size: int = 22
@export var name_font_size: int = 44
@export var tag_font_size: int = 22
@export var header_height: float = 40.0
@export var card_height: float = 76.0
@export var card_gap: float = 10.0
@export var bar_width: float = 6.0
@export var text_inset: float = 28.0
@export var tag_inset: float = 110.0
## How far the card's cut corner reaches in from its bottom-right.
@export var corner_cut: float = 16.0
@export_range(0.0, 1.0) var empty_text_alpha: float = 0.45


func _ready() -> void:
	EventBus.player_joined.connect(queue_redraw.unbind(1))
	EventBus.player_left.connect(queue_redraw.unbind(1))
	EventBus.session_started.connect(queue_redraw)
	EventBus.session_ended.connect(queue_redraw.unbind(1))
	visibility_changed.connect(queue_redraw)


## What each slot shows, top to bottom: a player's name, or EMPTY_TEXT.
func get_slot_texts() -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	var peers: Array[int] = SquadNames.listed_peers()
	for slot: int in GameState.MAX_PLAYERS:
		texts.append(SquadNames.name_of(peers[slot]) if slot < peers.size() else EMPTY_TEXT)
	return texts


func _draw() -> void:
	draw_string(
		small_font, Vector2(0.0, header_font_size), HEADER, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
		header_font_size, dim_color
	)
	var peers: Array[int] = SquadNames.listed_peers()
	for slot: int in GameState.MAX_PLAYERS:
		var top: float = header_height + slot * (card_height + card_gap)
		if slot < peers.size():
			_draw_player(peers[slot], slot, top)
		else:
			_draw_empty(top)


func _draw_card(top: float, fill: Color) -> void:
	draw_colored_polygon(
		PackedVector2Array(
			[
				Vector2(0.0, top),
				Vector2(size.x, top),
				Vector2(size.x, top + card_height - corner_cut),
				Vector2(size.x - corner_cut, top + card_height),
				Vector2(0.0, top + card_height),
			]
		),
		fill
	)


func _draw_player(peer_id: int, slot: int, top: float) -> void:
	var slot_color: Color = UiPalette.squad_color(slot)
	_draw_card(top, plate_color)
	draw_rect(Rect2(0.0, top, bar_width, card_height), slot_color)
	var baseline: float = top + card_height * 0.5 + name_font_size * 0.34
	draw_string(
		font, Vector2(text_inset, baseline), SquadNames.name_of(peer_id), HORIZONTAL_ALIGNMENT_LEFT,
		-1.0, name_font_size, color
	)
	draw_string(
		small_font, Vector2(tag_inset, baseline - 4.0), SquadNames.tag_of(peer_id),
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, tag_font_size, slot_color
	)


func _draw_empty(top: float) -> void:
	_draw_card(top, empty_plate_color)
	draw_rect(Rect2(0.0, top, bar_width, card_height), Color(dim_color, empty_text_alpha))
	var baseline: float = top + card_height * 0.5 + tag_font_size * 0.34
	draw_string(
		small_font, Vector2(text_inset, baseline), EMPTY_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
		tag_font_size, Color(dim_color, empty_text_alpha)
	)
