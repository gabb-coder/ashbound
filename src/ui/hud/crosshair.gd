class_name HudCrosshair
extends Control
## Crosshair drawn at the centre of this control. The four ticks open when the
## local player fires or moves and close again at rest; a cross flashes over
## them when the host confirms one of the local player's hits. The ticks fade
## out while the weapon is at the eye (its own sight takes over) or lowered.

const HEAD_ZONE: StringName = &"head"
const TICK_DIRECTIONS: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
const MARKER_DIRECTIONS: Array[Vector2] = [
	Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0)
]

@export_group("Ticks")
@export var color: Color = UiPalette.BONE
@export var outline_color: Color = UiPalette.OUTLINE
## Distance from the centre to the start of each tick, at rest.
@export var rest_gap: float = 7.0
@export var tick_length: float = 9.0
@export var thickness: float = 2.0
@export var outline_width: float = 1.5
@export var dot_radius: float = 1.5

@export_group("Spread")
## How far each shot opens the ticks.
@export var shot_kick: float = 5.0
## How far the ticks open per metre per second the view is moving.
@export var move_spread: float = 1.6
@export var max_spread: float = 20.0
## How fast the ticks close again, in pixels per second.
@export var recover_speed: float = 46.0

@export_group("Hit marker")
@export var hit_color: Color = UiPalette.BONE
@export var head_hit_color: Color = UiPalette.EMBER_HOT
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

var _kick: float = 0.0
var _move: float = 0.0
var _marker_left: float = 0.0
var _marker_color: Color = Color.WHITE
var _marker_scale: float = 1.0
## How visible the ticks and dot are, 0 to 1. The hit marker ignores it.
var _ticks_alpha: float = 1.0
var _last_view_position: Vector3 = Vector3.ZERO
var _has_view_position: bool = false


func _ready() -> void:
	EventBus.local_shot_fired.connect(_on_local_shot_fired)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.world_origin_shifted.connect(_on_world_origin_shifted)
	EventBus.local_view_changed.connect(_on_local_view_changed)


func _process(delta: float) -> void:
	_kick = move_toward(_kick, 0.0, recover_speed * delta)
	_move = minf(_view_speed(delta) * move_spread, max_spread)
	_marker_left = maxf(_marker_left - delta, 0.0)
	queue_redraw()


func is_showing_hitmarker() -> bool:
	return _marker_left > 0.0


func get_marker_color() -> Color:
	return _marker_color


## How visible the ticks and dot are, 0 to 1.
func get_ticks_alpha() -> float:
	return _ticks_alpha


## How far the ticks are open beyond their rest position, in pixels.
func get_spread() -> float:
	return minf(_kick + _move, max_spread)


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	var gap: float = rest_gap + get_spread()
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


## Speed of the view through the world, in metres per second.
func _view_speed(delta: float) -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or delta <= 0.0:
		_has_view_position = false
		return 0.0
	var now: Vector3 = camera.global_position
	var speed: float = now.distance_to(_last_view_position) / delta if _has_view_position else 0.0
	_last_view_position = now
	_has_view_position = true
	return speed


func _show_marker(marker_color: Color, marker_scale: float) -> void:
	_marker_color = marker_color
	_marker_scale = marker_scale
	_marker_left = hitmarker_seconds
	queue_redraw()


func _on_local_view_changed(aim_amount: float, lowered_amount: float) -> void:
	_ticks_alpha = (1.0 - aim_amount) * (1.0 - lowered_amount)


func _on_local_shot_fired(_end_world_position: Vector3, _did_hit: bool) -> void:
	_kick = minf(_kick + shot_kick, max_spread)


## Hits by other players are not shown; this is confirmation of your own.
func _on_damage_dealt(
	_target_id: int, _amount: float, hit_zone: StringName, attacker_peer_id: int
) -> void:
	if attacker_peer_id == NetManager.local_peer_id():
		_show_marker(head_hit_color if hit_zone == HEAD_ZONE else hit_color, 1.0)


func _on_enemy_killed(_enemy_id: int, killer_peer_id: int, _world_position: Vector3) -> void:
	if killer_peer_id == NetManager.local_peer_id():
		_show_marker(kill_color, kill_scale)


## An origin shift moves the camera without the view having moved.
func _on_world_origin_shifted(shift: Vector3) -> void:
	_last_view_position -= shift
