class_name HudCrosshair
extends Control
## Crosshair drawn at the centre of this control. The four ticks mark the edge
## of the cone the next shot scatters within, as the weapon's spread model
## gives it, so they open and close exactly as the weapon's accuracy does. A
## cross flashes over them when the host confirms one of the local player's
## hits. The ticks fade out while the weapon is at the eye (its own sight
## takes over) or lowered.

## Hits on it are critical when this peer does not know the target.
const HEAD_ZONE: StringName = &"head"
const TICK_DIRECTIONS: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
const MARKER_DIRECTIONS: Array[Vector2] = [
	Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0)
]

@export_group("Ticks")
@export var color: Color = UiPalette.BONE
@export var outline_color: Color = UiPalette.OUTLINE
## Closest the ticks come to the centre, however accurate the weapon is.
@export var min_gap: float = 5.0
@export var tick_length: float = 9.0
@export var thickness: float = 2.0
@export var outline_width: float = 1.5
@export var dot_radius: float = 1.5

@export_group("Hit marker")
@export var hit_color: Color = UiPalette.BONE
## For hits on a critical zone (Damageable.is_critical_zone).
@export var critical_hit_color: Color = UiPalette.EMBER_HOT
@export var kill_color: Color = UiPalette.DANGER
@export var hitmarker_seconds: float = 0.18
## Distance from the centre to the start of each stroke when it appears; the
## strokes move outward as the marker fades.
@export var marker_gap: float = 8.0
@export var marker_length: float = 10.0
@export var marker_travel: float = 5.0
@export var marker_thickness: float = 2.5
## How much larger the marker is for a kill.
@export var kill_scale: float = 1.5

## Shot spread at the last two physics steps it changed on, degrees, and
## the step the latest arrived on.
var _spread_degrees: float = 0.0
var _previous_spread_degrees: float = 0.0
var _spread_frame: int = -1
var _marker_left: float = 0.0
var _marker_color: Color = Color.WHITE
var _marker_scale: float = 1.0
## How visible the ticks and dot are, 0 to 1. The hit marker ignores it.
var _ticks_alpha: float = 1.0


func _ready() -> void:
	EventBus.local_spread_changed.connect(_on_local_spread_changed)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.local_view_changed.connect(_on_local_view_changed)


func _process(delta: float) -> void:
	_marker_left = maxf(_marker_left - delta, 0.0)
	queue_redraw()


func is_showing_hitmarker() -> bool:
	return _marker_left > 0.0


func get_marker_color() -> Color:
	return _marker_color


## How visible the ticks and dot are, 0 to 1.
func get_ticks_alpha() -> float:
	return _ticks_alpha


## Half-angle of the cone the ticks are showing, degrees: the spread model's
## answer, drawn smoothly between the physics steps it changes on.
func get_shown_spread_degrees() -> float:
	if Engine.get_physics_frames() != _spread_frame:
		return _spread_degrees
	return lerpf(
		_previous_spread_degrees, _spread_degrees, Engine.get_physics_interpolation_fraction()
	)


## Distance from the centre to the start of each tick, in pixels: where the
## edge of the shot cone falls on screen through the current camera.
func get_gap() -> float:
	return maxf(min_gap, pixels_for_angle(get_shown_spread_degrees()))


## How far from the centre of the screen a direction `degrees` off the view
## axis is drawn, in pixels. Zero without a camera.
func pixels_for_angle(degrees: float) -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return 0.0
	var half_height: float = get_viewport_rect().size.y * 0.5
	return tan(deg_to_rad(degrees)) / tan(deg_to_rad(camera.fov) * 0.5) * half_height


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	var gap: float = get_gap()
	for outlined: bool in [true, false]:
		var pass_color: Color = outline_color if outlined else color
		pass_color.a *= _ticks_alpha
		var grow: float = outline_width if outlined else 0.0
		for direction: Vector2 in TICK_DIRECTIONS:
			draw_line(
				centre + direction * (gap - grow),
				centre + direction * (gap + tick_length + grow),
				pass_color,
				thickness + grow * 2.0
			)
		draw_circle(centre, dot_radius + grow, pass_color)
	if is_showing_hitmarker():
		_draw_marker(centre)


func _draw_marker(centre: Vector2) -> void:
	var fade: float = _marker_left / hitmarker_seconds
	var start: float = (marker_gap + marker_travel * (1.0 - fade)) * _marker_scale
	var marker: Color = Color(_marker_color, fade)
	var edge: Color = Color(outline_color, outline_color.a * fade)
	for direction: Vector2 in MARKER_DIRECTIONS:
		var along: Vector2 = direction.normalized()
		var from: Vector2 = centre + along * start
		var to: Vector2 = centre + along * (start + marker_length * _marker_scale)
		draw_line(from, to, edge, marker_thickness + outline_width * 2.0)
		draw_line(from, to, marker, marker_thickness)


func _show_marker(marker_color: Color, marker_scale: float) -> void:
	_marker_color = marker_color
	_marker_scale = marker_scale
	_marker_left = hitmarker_seconds
	queue_redraw()


func _on_local_view_changed(aim_amount: float, lowered_amount: float) -> void:
	_ticks_alpha = (1.0 - aim_amount) * (1.0 - lowered_amount)


func _on_local_spread_changed(spread_degrees: float) -> void:
	_previous_spread_degrees = _spread_degrees
	_spread_degrees = spread_degrees
	_spread_frame = Engine.get_physics_frames()


## Hits by other players are not shown; this is confirmation of your own.
func _on_damage_dealt(
	target_id: int, _amount: float, hit_zone: StringName, attacker_peer_id: int
) -> void:
	if attacker_peer_id != NetManager.local_peer_id():
		return
	var target: Damageable = Combat.get_target(target_id)
	var critical: bool = hit_zone == HEAD_ZONE
	if target != null:
		critical = target.is_critical_zone(hit_zone)
	_show_marker(critical_hit_color if critical else hit_color, 1.0)


func _on_enemy_killed(_enemy_id: int, killer_peer_id: int, _world_position: Vector3) -> void:
	if killer_peer_id == NetManager.local_peer_id():
		_show_marker(kill_color, kill_scale)
