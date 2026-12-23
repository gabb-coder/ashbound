class_name ObjectiveLine
extends Control
## What the crew is to do now, under the compass, with how far away it is;
## the compass is told its direction. Read from what every peer knows, so
## everyone in the session is given the same order. While it takes a lid and
## nobody has one, the order is to fetch one, and the mark is on the nearest
## that is free. A new order comes in bright and settles.

const DISTANCE_FORMAT: String = "%d M"
const PLACE_GROUP: StringName = &"story_place"
const PLACE_ID: StringName = &"place_id"

@export var text_font: Font
@export var text_font_size: int = 24
@export var color: Color = UiPalette.BONE
@export var new_color: Color = UiPalette.EMBER_HOT
@export var distance_color: Color = UiPalette.EMBER_HOT
@export var outline_color: Color = UiPalette.OUTLINE
@export var shade_color: Color = Color(UiPalette.SOOT, 0.66)
## How far beyond the words the band behind them takes to fade away, px.
@export var shade_fade: float = 110.0
## Between the order and the distance, px.
@export var distance_gap: float = 22.0
## How long a new order takes to come in, and then to settle, s.
@export var fade_in_seconds: float = 0.35
@export var settle_seconds: float = 3.0

## Where to mark the direction. Set before it enters the tree.
var compass: HudCompass

var _chapter: ChapterData
var _text: String = ""
var _target: StringName = &""
## The mark goes to a lid instead of `_target`.
var _is_fetching: bool = false
## Whole metres to the target; -1 while there is none, or it is not here.
var _distance: int = -1
## Since the order last changed, s.
var _age: float = 0.0
var _is_stale: bool = true
var _is_host_silent: bool = false


func _ready() -> void:
	EventBus.story_changed.connect(_on_story_changed.unbind(2))
	EventBus.story_step_changed.connect(_on_story_changed.unbind(2))
	EventBus.story_carry_changed.connect(_on_story_changed.unbind(4))
	EventBus.host_silent_changed.connect(_on_host_silent_changed)
	_is_host_silent = NetManager.is_host_silent()


func _process(delta: float) -> void:
	if _is_stale:
		_read_state()
	_point()
	# HudLinkNotice takes this place while the host is silent.
	visible = not _text.is_empty() and not _is_host_silent
	if _age < fade_in_seconds + settle_seconds:
		_age += delta
		queue_redraw()


## The order as it is shown.
func get_text() -> String:
	return _text


func get_distance() -> int:
	return _distance


## The place `id` in the yard, or null while it is not there. A place is a
## Node3D in the group `story_place`, named by a property or by metadata.
func find_place(id: StringName) -> Node3D:
	if id == &"":
		return null
	for node: Node in get_tree().get_nodes_in_group(PLACE_GROUP):
		var named: Variant = node.get(PLACE_ID)
		if named == null:
			named = node.get_meta(PLACE_ID, &"")
		if named == id:
			return node as Node3D
	return null


## The nearest lid to `from` (local) that somebody could take, or null.
func find_free_lid(from: Vector3) -> Lid:
	var nearest: Lid = null
	for node: Node in get_tree().get_nodes_in_group(Lid.GROUP):
		var lid: Lid = node as Lid
		if not lid.is_free():
			continue
		var is_nearer: bool = nearest == null or (
			from.distance_squared_to(lid.global_position)
			< from.distance_squared_to(nearest.global_position)
		)
		if is_nearer:
			nearest = lid
	return nearest


func _on_story_changed() -> void:
	_is_stale = true


func _on_host_silent_changed(is_silent: bool) -> void:
	_is_host_silent = is_silent


func _read_state() -> void:
	_is_stale = false
	if _chapter == null or _chapter.id != Story.state.flag(StoryState.CHAPTER):
		_chapter = StoryHud.current_chapter()
	var step: StoryStep = null
	if _chapter != null:
		step = _chapter.get_step(Story.state.flag(StoryState.STEP))
	var order: String = step.objective_text(Story.state) if step != null else ""
	_target = step.objective_target(Story.state) if step != null else &""
	_is_fetching = step != null and step.needs_fetching(Story.state, LidPlace.is_any_carried())
	if _is_fetching:
		order = step.fetch_objective
	order = order.trim_suffix(".").to_upper()
	if order != _text:
		_text = order
		_age = 0.0
		queue_redraw()


func _point() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var place: Node3D = null
	if _is_fetching and camera != null:
		place = find_free_lid(camera.global_position)
	elif not _is_fetching:
		place = find_place(_target)
	var distance: int = -1
	if camera == null or place == null or _text.is_empty():
		compass.point_nowhere()
	else:
		var way: Vector3 = place.global_position - camera.global_position
		way.y = 0.0
		distance = roundi(way.length())
		compass.point_at(HudCompass.heading_from_forward(way))
	if distance != _distance:
		_distance = distance
		queue_redraw()


func _draw() -> void:
	if _text.is_empty():
		return
	var distance: String = DISTANCE_FORMAT % _distance if _distance >= 0 else ""
	var text_width: float = _width_of(_text)
	var width: float = text_width
	if not distance.is_empty():
		width += distance_gap + _width_of(distance)
	var alpha: float = smoothstep(0.0, fade_in_seconds, _age)
	var newness: float = 1.0 - smoothstep(0.0, settle_seconds, _age - fade_in_seconds)
	var left: float = (size.x - width) * 0.5
	_draw_shade(width, alpha)
	_draw_text(_text, left, Color(color.lerp(new_color, newness), alpha))
	_draw_text(distance, left + text_width + distance_gap, Color(distance_color, alpha))


## A band behind the words, for a bright sky, gone softly at both ends.
func _draw_shade(width: float, alpha: float) -> void:
	var middle: float = size.x * 0.5
	var full: Color = Color(shade_color, shade_color.a * alpha)
	var clear: Color = Color(shade_color, 0.0)
	draw_rect(Rect2(middle - width * 0.5, 0.0, width, size.y), full)
	for side: float in [-1.0, 1.0]:
		var near: float = middle + side * width * 0.5
		var far: float = near + side * shade_fade
		draw_polygon(
			PackedVector2Array(
				[
					Vector2(near, 0.0), Vector2(far, 0.0),
					Vector2(far, size.y), Vector2(near, size.y),
				]
			),
			PackedColorArray([full, clear, clear, full])
		)


func _draw_text(text: String, left: float, tint: Color) -> void:
	var at: Vector2 = Vector2(left, size.y * 0.5 + text_font_size * 0.34)
	draw_string_outline(
		text_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_font_size, 5,
		Color(outline_color, outline_color.a * tint.a)
	)
	draw_string(text_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_font_size, tint)


func _width_of(text: String) -> float:
	return text_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_font_size).x
