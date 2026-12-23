class_name HudHoldPrompt
extends Control
## What the local player could do with E, and how far it has got: "Hold E  -
## Take a lid", with a bar that fills while they, or friends, are at it and
## shows what was done before. With a lid in their hands, how to put it down.
## Hidden while there is a teammate to revive, whose prompt goes there
## (HudDownedOverlay). At a vent where nothing can be done, why.
##
## It shows the thing PlayerHandsLink finds (EventBus.
## local_hold_target_changed) as Story and the Holdable have it, and decides
## nothing.

const HOLD_FORMAT: String = "Hold %s  -  %s"
const PUT_DOWN_FORMAT: String = "%s  -  Put the lid down"
const TAP_FORMAT: String = "Tap %s  -  Put the lid down"
const HOLDS: HoldSettings = preload("res://src/story/default_hold_settings.tres")

@export var font: Font
@export var detail_font: Font
@export var text_color: Color = UiPalette.BONE
@export var detail_color: Color = Color(UiPalette.BONE, 0.85)
@export var fill_color: Color = UiPalette.EMBER_HOT
@export var track_color: Color = Color(1.0, 1.0, 1.0, 0.18)
@export var outline_color: Color = UiPalette.OUTLINE
## Behind each line, so that it reads over sunlit ground.
@export var shade_color: Color = Color(UiPalette.SOOT, 0.5)

@export_group("Layout")
@export var font_size: int = 26
@export var detail_font_size: int = 22
## Below the centre of the screen, px: the baseline of the prompt (as the
## revive prompt's), the top of the bar, and the baseline of the line on
## putting the lid down.
@export var prompt_offset: float = 162.0
@export var bar_offset: float = 176.0
@export var detail_offset: float = 212.0
@export var bar_size: Vector2 = Vector2(220.0, 5.0)
## How far the shade reaches past a line, px.
@export var shade_margin: Vector2 = Vector2(12.0, 1.0)

var _thing: Holdable
var _revive_target: int = 0
var _was_showing: bool = false
var _notice: String = ""


func _ready() -> void:
	EventBus.local_hold_target_changed.connect(_on_local_hold_target_changed)
	EventBus.local_revive_target_changed.connect(_on_local_revive_target_changed)


## Redrawn every frame while anything is shown: the bar fills.
func _process(_delta: float) -> void:
	_notice = _find_notice()
	var showing: bool = (
		get_prompt_text() != "" or get_put_down_text() != "" or get_notice_text() != ""
	)
	if showing or _was_showing:
		queue_redraw()
	_was_showing = showing


func get_prompt_text() -> String:
	if not is_instance_valid(_thing) or _is_reviving():
		return ""
	return HOLD_FORMAT % [_key(), _thing.prompt]


## What stands in the prompt's place while there is nothing to hold.
func get_notice_text() -> String:
	return _notice if get_prompt_text() == "" and not _is_reviving() else ""


## With something to hold in reach, only a tap puts the lid down.
func get_put_down_text() -> String:
	if not Story.is_active() or Story.carried_by(NetManager.local_player_id()) == &"":
		return ""
	if _is_reviving():
		return ""
	return (PUT_DOWN_FORMAT if get_prompt_text() == "" else TAP_FORMAT) % _key()


## The share done of what the prompt is about, 0 to 1.
func get_share() -> float:
	if not is_instance_valid(_thing):
		return 0.0
	var hold: StoryHold = Story.get_hold(_thing.id)
	if hold == null or hold.ends_at <= hold.started_at:
		return clampf(_thing.progress.call(), 0.0, 1.0)
	var passed: float = NetManager.session_time() - hold.started_at
	return clampf(passed / (hold.ends_at - hold.started_at), 0.0, 1.0)


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	_draw_centred(font, get_prompt_text(), font_size, centre.y + prompt_offset, text_color)
	_draw_centred(
		detail_font, get_notice_text(), detail_font_size, centre.y + prompt_offset, detail_color
	)
	_draw_centred(
		detail_font, get_put_down_text(), detail_font_size, centre.y + detail_offset, detail_color
	)
	var is_under_way: bool = is_instance_valid(_thing) and Story.get_hold(_thing.id) != null
	if get_prompt_text() == "" or not (is_under_way or get_share() > 0.0):
		return
	var bar: Rect2 = Rect2(centre + Vector2(-bar_size.x * 0.5, bar_offset), bar_size)
	draw_rect(bar.grow(1.0), outline_color)
	draw_rect(bar, track_color)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * get_share(), bar.size.y)), fill_color)


func _draw_centred(
	text_font: Font, text: String, text_size: int, baseline: float, tint: Color
) -> void:
	if text.is_empty():
		return
	var width: float = text_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size).x
	var at: Vector2 = Vector2((size.x - width) * 0.5, baseline)
	var top: Vector2 = Vector2(at.x, at.y - text_font.get_ascent(text_size))
	var line: Rect2 = Rect2(top, Vector2(width, text_font.get_height(text_size)))
	draw_rect(line.grow_individual(
		shade_margin.x, shade_margin.y, shade_margin.x, shade_margin.y), shade_color)
	draw_string_outline(
		text_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size, 5, outline_color
	)
	draw_string(text_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size, tint)


## What the vent the player stands at and looks at has to say to them.
func _find_notice() -> String:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not Story.is_active():
		return ""
	for node: Node in get_tree().get_nodes_in_group(StoryLevel.PLACE_GROUP):
		var vent: Vent = node as Vent
		if vent == null:
			continue
		var hold: Holdable = vent.get_holdables()[0]
		var way: Vector3 = hold.global_position - camera.global_position
		var angle: float = way.angle_to(-camera.global_basis.z)
		if way.length() <= hold.reach and angle <= deg_to_rad(HOLDS.look_angle_degrees):
			return vent.notice_for(NetManager.local_player_id())
	return ""


func _key() -> String:
	return HudDownedOverlay.action_key_name(HudDownedOverlay.INTERACT_ACTION)


## Whether E is for a teammate now, or this player is in no state to use it.
func _is_reviving() -> bool:
	var health: PlayerHealth = Combat.player_health
	return (
		_revive_target != 0
		or health.get_condition(NetManager.local_player_id()) != PlayerCondition.Kind.ALIVE
	)


func _on_local_hold_target_changed(id: StringName) -> void:
	_thing = Carry.find(get_tree(), id) if id != &"" else null


func _on_local_revive_target_changed(target_peer_id: int) -> void:
	_revive_target = target_peer_id
