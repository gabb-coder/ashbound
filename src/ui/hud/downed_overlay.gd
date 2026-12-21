class_name HudDownedOverlay
extends Control
## What the local player needs to know while down or dead, and the prompt to
## revive a downed teammate:
## - downed: "BLEEDING OUT 0:27"; while a teammate revives them, a ring that
##   fills over the revive and "P2 REVIVING";
## - dead: "RESPAWN IN 5";
## - up, next to a downed teammate: "HOLD [E] TO REVIVE P3", naming the key
##   the interact action is bound to; while holding, the ring and
##   "REVIVING P3".
## The host sends the times on the session clock; they are counted down
## against NetManager.session_time(). Only the local player's own state is
## shown (NetManager.local_player_id()).

const BLEEDING_FORMAT: String = "BLEEDING OUT %s"
const RESPAWN_FORMAT: String = "RESPAWN IN %d"
const REVIVED_BY_FORMAT: String = "%s REVIVING"
const REVIVING_FORMAT: String = "REVIVING %s"
const PROMPT_FORMAT: String = "HOLD [%s] TO REVIVE %s"
const CLOCK_FORMAT: String = "%d:%02d"
const SECONDS_PER_MINUTE: float = 60.0
const INTERACT_ACTION: StringName = &"interact"
## Display servers that can name a physical key in the player's own layout.
## Others (headless among them) log an error when asked.
const LAYOUT_AWARE_SERVERS: PackedStringArray = ["Windows", "X11", "macOS", "Wayland"]
const RING_SEGMENTS: int = 48

@export var font: Font
@export var detail_font: Font
@export var status_color: Color = UiPalette.DANGER
@export var text_color: Color = UiPalette.BONE
@export var ring_color: Color = UiPalette.TEAL
@export var ring_track_color: Color = Color(1.0, 1.0, 1.0, 0.14)
@export var outline_color: Color = UiPalette.OUTLINE

@export_group("Layout")
@export var status_font_size: int = 40
@export var detail_font_size: int = 22
## Baselines below the centre of the screen, px: the status line, the line
## under it, and the revive prompt. The prompt clears the kill banner (HUD
## Root/KillFeed/Banner, 92 to 136 px below the centre), which can show at
## the same time; the status lines show only while down, when it never does.
@export var status_offset: float = 150.0
@export var detail_offset: float = 184.0
@export var prompt_offset: float = 162.0
## The revive ring, drawn around the centre of the screen, px.
@export var ring_radius: float = 34.0
@export var ring_width: float = 5.0

var _condition: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
## When the local player's bleed-out or respawn timer ends, session clock.
var _timer_ends_at: float = 0.0
## The other side of the revive the local player is in: who is reviving
## them, or whom they are reviving (`_revive_is_mine`). 0 for none.
var _revive_other: int = 0
var _revive_is_mine: bool = false
var _revive_started_at: float = 0.0
var _revive_ends_at: float = 0.0
## The downed teammate the local player could revive now; 0 for none.
var _revive_target: int = 0
var _was_showing: bool = false


## `seconds` as a countdown clock, m:ss, rounded up so that it reads 0:00
## only once the time is over.
static func format_clock(seconds: float) -> String:
	var whole: int = maxi(ceili(seconds), 0)
	return CLOCK_FORMAT % [floori(whole / SECONDS_PER_MINUTE), whole % int(SECONDS_PER_MINUTE)]


## The name of the input `action` is bound to first, as the player would
## look for it on their keyboard or mouse.
static func action_key_name(action: StringName) -> String:
	var events: Array[InputEvent] = InputMap.action_get_events(action)
	if events.is_empty():
		return String(action).to_upper()
	var key: InputEventKey = events[0] as InputEventKey
	if key == null:
		return events[0].as_text().to_upper()
	if key.keycode != KEY_NONE:
		return OS.get_keycode_string(key.keycode).to_upper()
	if LAYOUT_AWARE_SERVERS.has(DisplayServer.get_name()):
		var label: Key = DisplayServer.keyboard_get_label_from_physical(key.physical_keycode)
		if label != KEY_NONE:
			return OS.get_keycode_string(label).to_upper()
	return key.as_text_physical_keycode().to_upper()


func _ready() -> void:
	EventBus.player_condition_changed.connect(_on_player_condition_changed)
	EventBus.revive_progress_changed.connect(_on_revive_progress_changed)
	EventBus.local_revive_target_changed.connect(_on_local_revive_target_changed)
	EventBus.player_left.connect(_on_player_left)
	EventBus.session_started.connect(_reset)
	EventBus.session_ended.connect(_reset.unbind(1))


## Redrawn every frame while anything is shown, for the countdowns.
func _process(_delta: float) -> void:
	var showing: bool = _condition != PlayerCondition.Kind.ALIVE or _revive_other != 0
	showing = showing or _revive_target != 0
	if showing or _was_showing:
		queue_redraw()
	_was_showing = showing


func get_status_text() -> String:
	var left: float = _timer_ends_at - NetManager.session_time()
	match _condition:
		PlayerCondition.Kind.DOWNED:
			return BLEEDING_FORMAT % format_clock(left)
		PlayerCondition.Kind.DEAD:
			return RESPAWN_FORMAT % maxi(ceili(left), 0)
	return ""


func get_revive_text() -> String:
	if _revive_other == 0:
		return ""
	var format: String = REVIVING_FORMAT if _revive_is_mine else REVIVED_BY_FORMAT
	return format % SquadNames.name_of(_revive_other)


func get_prompt_text() -> String:
	var hidden: bool = _condition != PlayerCondition.Kind.ALIVE or _revive_is_mine
	if hidden or _revive_target == 0 or _revive_target == NetManager.local_player_id():
		return ""
	return PROMPT_FORMAT % [action_key_name(INTERACT_ACTION), SquadNames.name_of(_revive_target)]


## Share of the revive the local player is in that has passed, 0 to 1.
func get_revive_progress() -> float:
	if _revive_other == 0 or _revive_ends_at <= _revive_started_at:
		return 0.0
	var passed: float = NetManager.session_time() - _revive_started_at
	return clampf(passed / (_revive_ends_at - _revive_started_at), 0.0, 1.0)


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	if _revive_other != 0:
		draw_arc(centre, ring_radius, 0.0, TAU, RING_SEGMENTS, ring_track_color, ring_width, true)
		var start: float = -PI * 0.5
		var end: float = start + TAU * get_revive_progress()
		draw_arc(centre, ring_radius, start, end, RING_SEGMENTS, ring_color, ring_width, true)
	_draw_centred(font, get_status_text(), status_font_size, centre.y + status_offset, status_color)
	_draw_centred(
		detail_font, get_revive_text(), detail_font_size, centre.y + detail_offset, ring_color
	)
	_draw_centred(
		detail_font, get_prompt_text(), detail_font_size, centre.y + prompt_offset, text_color
	)


func _draw_centred(text_font: Font, text: String, font_size: int, baseline: float, tint: Color) -> void:
	if text.is_empty():
		return
	var width: float = text_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var at: Vector2 = Vector2((size.x - width) * 0.5, baseline)
	draw_string_outline(text_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 5, outline_color)
	draw_string(text_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, tint)


func _set_revive(other: int, is_mine: bool, started_at: float, ends_at: float) -> void:
	_revive_other = other
	_revive_is_mine = is_mine and other != 0
	_revive_started_at = started_at
	_revive_ends_at = ends_at


func _reset() -> void:
	_condition = PlayerCondition.Kind.ALIVE
	_timer_ends_at = 0.0
	_revive_target = 0
	_set_revive(0, false, 0.0, 0.0)


## A revive needs its reviver up and its target down; a change in either
## ends it here, whether or not the host also announces the end.
func _on_player_condition_changed(peer_id: int, condition: int, timer_ends_at: float) -> void:
	var local_id: int = NetManager.local_player_id()
	if peer_id == local_id:
		_condition = condition as PlayerCondition.Kind
		_timer_ends_at = timer_ends_at
	if _revive_other != 0:
		var target: int = _revive_other if _revive_is_mine else local_id
		var reviver: int = local_id if _revive_is_mine else _revive_other
		var target_up: bool = peer_id == target and condition != PlayerCondition.Kind.DOWNED
		if target_up or (peer_id == reviver and condition != PlayerCondition.Kind.ALIVE):
			_set_revive(0, false, 0.0, 0.0)


func _on_revive_progress_changed(
	target_peer_id: int, reviver_peer_id: int, started_at: float, ends_at: float
) -> void:
	var local_id: int = NetManager.local_player_id()
	if target_peer_id == local_id:
		_set_revive(reviver_peer_id, false, started_at, ends_at)
	elif reviver_peer_id == local_id:
		_set_revive(target_peer_id, true, started_at, ends_at)
	elif _revive_is_mine and target_peer_id == _revive_other:
		_set_revive(0, false, 0.0, 0.0)


func _on_local_revive_target_changed(target_peer_id: int) -> void:
	_revive_target = target_peer_id


func _on_player_left(peer_id: int) -> void:
	if peer_id == _revive_other:
		_set_revive(0, false, 0.0, 0.0)
	if peer_id == _revive_target:
		_revive_target = 0
