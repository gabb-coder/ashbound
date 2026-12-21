class_name HudDamageDirection
extends Control
## Arcs around the centre of the screen that point to where the local player
## was hurt from: up for ahead, right for the right, down for behind. Each
## arc keeps pointing at its source as the view turns and fades out over
## `fade_seconds`. The world tells the player first (the camera flinch and
## the sound, on the same frame); this says where it came from. Only hurts
## to the local player (NetManager.local_player_id()) are shown.

const DEGREES_IN_CIRCLE: float = 360.0
## Sources nearer than this to the eye across the ground give no direction, m.
const MIN_FLAT_DISTANCE: float = 0.05
const ARC_SEGMENTS: int = 24

@export var color: Color = UiPalette.DANGER
@export var outline_color: Color = UiPalette.OUTLINE
## How much of the circle each arc covers, degrees.
@export var arc_degrees: float = 40.0
## How long an arc takes to fade out, s.
@export var fade_seconds: float = 1.2
## Distance from the centre of the screen to the arc, px.
@export var radius: float = 180.0
@export var thickness: float = 7.0
@export var outline_width: float = 2.0
## Strength of the faintest arc, 0 to 1. A hit is drawn as strong as it
## lands (PlayerHealthSettings.hurt_share), so lighter hurts draw fainter.
@export_range(0.0, 1.0) var min_strength: float = 0.45
## Oldest arcs are dropped beyond this many.
@export var max_arcs: int = 6

## Canonical position, age in seconds and strength (0 to 1) of each arc.
var _sources: Array[Vector3] = []
var _ages: Array[float] = []
var _strengths: Array[float] = []


## Bearing of `source` from `eye` across the ground, degrees clockwise from
## the view's heading: 0 ahead, 90 right, 180 behind, 270 left. Taken from
## the view's right axis, so it holds at any pitch. NAN when the source is
## straight above or below the eye.
static func bearing_degrees(view_basis: Basis, eye: Vector3, source: Vector3) -> float:
	var right: Vector3 = Vector3(view_basis.x.x, 0.0, view_basis.x.z).normalized()
	var forward: Vector3 = Vector3.UP.cross(right)
	var to_source: Vector3 = Vector3(source.x - eye.x, 0.0, source.z - eye.z)
	if to_source.length() < MIN_FLAT_DISTANCE or right.is_zero_approx():
		return NAN
	var angle: float = rad_to_deg(atan2(to_source.dot(right), to_source.dot(forward)))
	return wrapf(angle, 0.0, DEGREES_IN_CIRCLE)


func _ready() -> void:
	EventBus.player_hurt.connect(_on_player_hurt)
	EventBus.session_started.connect(_clear)
	EventBus.session_ended.connect(_clear.unbind(1))


func _process(delta: float) -> void:
	if _ages.is_empty():
		return
	for index: int in range(_ages.size() - 1, -1, -1):
		_ages[index] += delta
		if _ages[index] >= fade_seconds:
			_remove(index)
	queue_redraw()


func get_active_count() -> int:
	return _ages.size()


## The bearing of each arc from the current camera, degrees, oldest first.
## NAN for an arc with no direction; empty without a camera.
func get_arc_bearings() -> PackedFloat32Array:
	var bearings: PackedFloat32Array = PackedFloat32Array()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return bearings
	var eye: Vector3 = WorldOrigin.to_world(camera.global_position)
	for source: Vector3 in _sources:
		bearings.append(bearing_degrees(camera.global_basis, eye, source))
	return bearings


## How visible the arc at `index` is now, 0 to 1.
func get_arc_alpha(index: int) -> float:
	return _strengths[index] * (1.0 - clampf(_ages[index] / fade_seconds, 0.0, 1.0))


func _draw() -> void:
	var bearings: PackedFloat32Array = get_arc_bearings()
	var centre: Vector2 = size * 0.5
	var half_width: float = deg_to_rad(arc_degrees) * 0.5
	for index: int in bearings.size():
		if is_nan(bearings[index]):
			continue
		# Bearing 0 is up the screen, which draw_arc measures as -90 degrees.
		var middle: float = deg_to_rad(bearings[index]) - PI * 0.5
		var alpha: float = get_arc_alpha(index)
		draw_arc(
			centre, radius, middle - half_width, middle + half_width, ARC_SEGMENTS,
			Color(outline_color, outline_color.a * alpha), thickness + outline_width * 2.0, true
		)
		draw_arc(
			centre, radius, middle - half_width, middle + half_width, ARC_SEGMENTS,
			Color(color, alpha), thickness, true
		)


func _remove(index: int) -> void:
	_sources.remove_at(index)
	_ages.remove_at(index)
	_strengths.remove_at(index)


func _clear() -> void:
	_sources.clear()
	_ages.clear()
	_strengths.clear()
	queue_redraw()


func _on_player_hurt(
	peer_id: int, amount: float, source_position: Vector3, _kind: StringName
) -> void:
	if peer_id != NetManager.local_player_id():
		return
	_sources.append(source_position)
	_ages.append(0.0)
	var strength: float = Combat.player_health.settings.hurt_share(amount)
	_strengths.append(clampf(strength, min_strength, 1.0))
	if _ages.size() > max_arcs:
		_remove(0)
	queue_redraw()
