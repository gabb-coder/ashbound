class_name HudDamageNumbers
extends Control
## Numbers that rise from a target when the host confirms one of the local
## player's hits. Each stays pinned to the place in the world where the hit
## landed while it drifts up the screen and fades.
##
## Arcade feedback: nothing is shown unless GameState.arcade_feedback is on.

@export var font: Font
@export var color: Color = UiPalette.BONE
## For hits on a critical zone (Damageable.is_critical_zone).
@export var critical_color: Color = UiPalette.EMBER_HOT
@export var outline_color: Color = UiPalette.OUTLINE
@export var font_size: int = 30
@export var critical_font_size: int = 42
@export var outline_size: int = 6
@export var lifetime_seconds: float = 0.8
## How far a number drifts up the screen over its life, in pixels.
@export var rise_pixels: float = 70.0
## Numbers start within this many pixels either side of the target.
@export var scatter_pixels: float = 36.0
## Height above the target's origin the numbers start from, in metres.
@export var height_offset: float = 1.7
## Oldest numbers are dropped beyond this many.
@export var max_numbers: int = 24

var _labels: Array[Label] = []
## Canonical position, age in seconds and sideways offset of each label.
var _anchors: Array[Vector3] = []
var _ages: Array[float] = []
var _offsets: Array[float] = []


func _ready() -> void:
	EventBus.damage_dealt.connect(_on_damage_dealt)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	for index: int in range(_labels.size() - 1, -1, -1):
		_ages[index] += delta
		if _ages[index] >= lifetime_seconds:
			_remove(index)
		else:
			_place(index, camera)


func get_active_count() -> int:
	return _labels.size()


func _place(index: int, camera: Camera3D) -> void:
	var label: Label = _labels[index]
	var local: Vector3 = WorldOrigin.to_local(_anchors[index])
	label.visible = camera != null and not camera.is_position_behind(local)
	if not label.visible:
		return
	var life: float = _ages[index] / lifetime_seconds
	var at: Vector2 = camera.unproject_position(local)
	at += Vector2(_offsets[index], -rise_pixels * ease(life, 0.4))
	label.position = at - label.size * 0.5
	label.modulate.a = 1.0 - ease(life, 3.0)


func _remove(index: int) -> void:
	_labels[index].queue_free()
	_labels.remove_at(index)
	_anchors.remove_at(index)
	_ages.remove_at(index)
	_offsets.remove_at(index)


func _on_damage_dealt(
	target_id: int, amount: float, hit_zone: StringName, attacker_peer_id: int
) -> void:
	if not GameState.arcade_feedback or attacker_peer_id != NetManager.local_peer_id():
		return
	var target: Damageable = Combat.get_target(target_id)
	if target == null:
		return
	var critical: bool = target.is_critical_zone(hit_zone)
	var label: Label = Label.new()
	label.text = str(roundi(amount))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", critical_font_size if critical else font_size)
	label.add_theme_color_override(&"font_color", critical_color if critical else color)
	label.add_theme_color_override(&"font_outline_color", outline_color)
	label.add_theme_constant_override(&"outline_size", outline_size)
	label.visible = false
	add_child(label)
	_labels.append(label)
	_anchors.append(target.get_world_position() + Vector3.UP * height_offset)
	_ages.append(0.0)
	_offsets.append(randf_range(-scatter_pixels, scatter_pixels))
	if _labels.size() > max_numbers:
		_remove(0)
