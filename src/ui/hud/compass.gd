class_name HudCompass
extends Control
## Strip across the top of the screen showing which way the view faces.
## North is the world's -Z axis. point_at() adds a mark over the strip in the
## direction of something to go to; without one it is drawn as it always was.

const DEGREES_IN_CIRCLE: float = 360.0
## The height of a figure, which never goes below the line, by the font's size.
const FIGURE_HEIGHT: float = 0.68
const HEADING_FORMAT: String = "%03d"
const POINTS: Dictionary[int, String] = {
	0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW",
}

@export var font: Font
@export var heading_font: Font
@export var color: Color = UiPalette.BONE
@export var minor_color: Color = UiPalette.ASH
@export var marker_color: Color = UiPalette.EMBER
@export var outline_color: Color = UiPalette.OUTLINE

@export_group("Strip")
@export var pixels_per_degree: float = 4.6
## Degrees between ticks. Compass points fall on every third tick.
@export var tick_degrees: int = 15
@export var point_tick_height: float = 12.0
@export var minor_tick_height: float = 6.0
@export var tick_width: float = 2.0
@export var point_font_size: int = 24
@export var cardinal_font_size: int = 30
## Share of the half-width, from the centre, over which marks stay fully
## visible before fading out towards the ends.
@export_range(0.0, 1.0) var fade_start: float = 0.45

@export_group("Heading")
@export var heading_font_size: int = 22
@export var marker_size: float = 8.0
## With a goal on the strip somebody steers by the number, in whatever light:
## it is drawn in the strip's own colour then, on a dark plate with soft edges.
## An outline as dark would close the figures up in a small window.
@export var steering_plate_color: Color = Color(UiPalette.OUTLINE, 0.45)
## How far the plate reaches past the figures, and how wide its edge fades, px.
@export var steering_plate_margin: Vector2 = Vector2(5.0, 2.0)
@export var steering_plate_fade: int = 4
## Height of the strip's tick line above the bottom of the control.
@export var baseline_from_bottom: float = 30.0

@export_group("Goal")
@export var goal_color: Color = UiPalette.EMBER_HOT
## Half the height of the goal's mark, px.
@export var goal_size: float = 11.0
## Height of the mark's middle above the top of the control, px.
@export var goal_rise: float = 7.0

var _heading: float = 0.0
## Bearing of the goal, degrees; NAN for none.
var _goal: float = NAN
var _plate: StyleBoxFlat = StyleBoxFlat.new()


## Heading in degrees for a view direction: 0 is north (-Z), 90 is east (+X).
static func heading_from_forward(forward: Vector3) -> float:
	return wrapf(rad_to_deg(atan2(forward.x, -forward.z)), 0.0, DEGREES_IN_CIRCLE)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	visible = camera != null
	if camera == null:
		return
	var heading: float = heading_from_forward(-camera.global_basis.z)
	if not is_equal_approx(heading, _heading):
		_heading = heading
		queue_redraw()


func get_heading() -> float:
	return _heading


## Marks `bearing` (degrees, as heading_from_forward() gives them).
func point_at(bearing: float) -> void:
	if is_nan(_goal) or not is_equal_approx(bearing, _goal):
		_goal = bearing
		queue_redraw()


func point_nowhere() -> void:
	if has_goal():
		_goal = NAN
		queue_redraw()


func has_goal() -> bool:
	return not is_nan(_goal)


## How far right of the middle the goal's mark is, px: at most the end of the
## strip, where it stays while the goal is further round than the strip shows.
func get_goal_offset() -> float:
	return clampf(_degrees_to_goal() * pixels_per_degree, -_goal_reach(), _goal_reach())


## What the heading is written in.
func get_heading_color() -> Color:
	return color if has_goal() else marker_color


## The plate the heading is on when its figures begin at `at` and are `width`
## wide: empty without a goal.
func get_heading_plate(at: Vector2, width: float) -> Rect2:
	if not has_goal():
		return Rect2()
	var high: float = heading_font_size * FIGURE_HEIGHT
	return Rect2(at - Vector2(0.0, high), Vector2(width, high)).grow_individual(
		steering_plate_margin.x, steering_plate_margin.y, steering_plate_margin.x, steering_plate_margin.y
	)


func _draw() -> void:
	var centre_x: float = size.x * 0.5
	var baseline: float = size.y - baseline_from_bottom
	var half_span: float = centre_x / pixels_per_degree
	var first: int = ceili((_heading - half_span) / tick_degrees) * tick_degrees
	for degrees: int in range(first, floori(_heading + half_span) + 1, tick_degrees):
		var x: float = centre_x + (degrees - _heading) * pixels_per_degree
		_draw_mark(posmod(degrees, int(DEGREES_IN_CIRCLE)), x, baseline, _fade_at(x, centre_x))
	_draw_heading(centre_x, baseline)
	if has_goal():
		_draw_goal(centre_x)


## Degrees to turn to face the goal, right positive.
func _degrees_to_goal() -> float:
	return rad_to_deg(angle_difference(deg_to_rad(_heading), deg_to_rad(_goal)))


func _goal_reach() -> float:
	return size.x * 0.5 - goal_size


## A diamond over the strip; at its ends, an arrow the way to turn.
func _draw_goal(centre_x: float) -> void:
	var offset: float = get_goal_offset()
	var at: Vector2 = Vector2(centre_x + offset, -goal_rise)
	var is_off_strip: bool = absf(_degrees_to_goal()) * pixels_per_degree > _goal_reach()
	var way: float = signf(offset)
	var shape: PackedVector2Array = PackedVector2Array(
		[Vector2.UP, Vector2.RIGHT * 0.75, Vector2.DOWN, Vector2.LEFT * 0.75]
	)
	if is_off_strip:
		shape = PackedVector2Array(
			[Vector2(way, 0.0), Vector2(-way * 0.5, -1.0), Vector2(-way * 0.5, 1.0)]
		)
	var placed: Transform2D = Transform2D(0.0, Vector2.ONE * goal_size, 0.0, at)
	var points: PackedVector2Array = placed * shape
	var edge: PackedVector2Array = points.duplicate()
	edge.append(points[0])
	draw_polyline(edge, outline_color, 5.0)
	draw_colored_polygon(points, goal_color)


func _draw_mark(degrees: int, x: float, baseline: float, fade: float) -> void:
	var point: String = POINTS.get(degrees, "")
	var is_point: bool = not point.is_empty()
	var height: float = point_tick_height if is_point else minor_tick_height
	var mark: Color = Color(color if is_point else minor_color, fade)
	draw_line(Vector2(x, baseline), Vector2(x, baseline - height), mark, tick_width)
	if not is_point:
		return
	var font_size: int = cardinal_font_size if point.length() == 1 else point_font_size
	var width: float = font.get_string_size(point, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var at: Vector2 = Vector2(x - width * 0.5, baseline - height - 6.0)
	draw_string_outline(
		font, at, point, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 4,
		Color(outline_color, outline_color.a * fade)
	)
	draw_string(font, at, point, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, mark)


func _draw_heading(centre_x: float, baseline: float) -> void:
	var text: String = HEADING_FORMAT % (roundi(_heading) % int(DEGREES_IN_CIRCLE))
	var width: float = heading_font.get_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, heading_font_size
	).x
	var at: Vector2 = Vector2(centre_x - width * 0.5, size.y)
	if has_goal():
		_plate.bg_color = steering_plate_color
		_plate.shadow_color = steering_plate_color
		_plate.shadow_size = steering_plate_fade
		draw_style_box(_plate, get_heading_plate(at, width))
	var tip: Vector2 = Vector2(centre_x, baseline + 4.0)
	draw_colored_polygon(
		PackedVector2Array(
			[
				tip,
				tip + Vector2(-marker_size * 0.6, marker_size),
				tip + Vector2(marker_size * 0.6, marker_size),
			]
		),
		marker_color
	)
	if not has_goal():
		draw_string_outline(
			heading_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, heading_font_size, 4, outline_color
		)
	draw_string(
		heading_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, heading_font_size, get_heading_color()
	)


func _fade_at(x: float, centre_x: float) -> float:
	var from_centre: float = absf(x - centre_x) / centre_x
	return 1.0 - smoothstep(fade_start, 1.0, from_centre)
