class_name HudCompass
extends Control
## Strip across the top of the screen showing which way the view faces.
## North is the world's -Z axis.

const DEGREES_IN_CIRCLE: float = 360.0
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
## Height of the strip's tick line above the bottom of the control.
@export var baseline_from_bottom: float = 30.0

var _heading: float = 0.0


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


func _draw() -> void:
	var centre_x: float = size.x * 0.5
	var baseline: float = size.y - baseline_from_bottom
	var half_span: float = centre_x / pixels_per_degree
	var first: int = ceili((_heading - half_span) / tick_degrees) * tick_degrees
	for degrees: int in range(first, floori(_heading + half_span) + 1, tick_degrees):
		var x: float = centre_x + (degrees - _heading) * pixels_per_degree
		_draw_mark(posmod(degrees, int(DEGREES_IN_CIRCLE)), x, baseline, _fade_at(x, centre_x))
	_draw_heading(centre_x, baseline)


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
	var text: String = HEADING_FORMAT % (roundi(_heading) % int(DEGREES_IN_CIRCLE))
	var width: float = heading_font.get_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, heading_font_size
	).x
	var at: Vector2 = Vector2(centre_x - width * 0.5, size.y)
	draw_string_outline(
		heading_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, heading_font_size, 4, outline_color
	)
	draw_string(
		heading_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, heading_font_size, marker_color
	)


func _fade_at(x: float, centre_x: float) -> float:
	var from_centre: float = absf(x - centre_x) / centre_x
	return 1.0 - smoothstep(fade_start, 1.0, from_centre)
