class_name DroneFigure
extends Node3D
## Looks of a practice drone: a glowing core and a health bar that follow its
## health, and a flash when it is hit. Cosmetic only.

@export var healthy_color: Color = Color(1.0, 0.5, 0.12)
@export var hurt_color: Color = Color(1.0, 0.1, 0.06)
@export var core_energy: float = 3.5
## Extra core brightness at the moment of a hit, fading over flash_seconds.
@export var flash_energy: float = 14.0
@export var flash_seconds: float = 0.18

var _flash_tween: Tween

@onready var _core: MeshInstance3D = $Core
@onready var _health_bar: MeshInstance3D = $HealthBar
## Both materials are local to each drone, so one drone's state never shows
## on another.
@onready var _core_material: StandardMaterial3D = _core.get_surface_override_material(0)
@onready var _bar_material: ShaderMaterial = _health_bar.get_surface_override_material(0)


func set_health_ratio(ratio: float) -> void:
	var clamped: float = clampf(ratio, 0.0, 1.0)
	_core_material.emission = hurt_color.lerp(healthy_color, clamped)
	_core_material.albedo_color = _core_material.emission
	_bar_material.set_shader_parameter(&"fill", clamped)


func flash_hit() -> void:
	if _flash_tween != null:
		_flash_tween.kill()
	_core_material.emission_energy_multiplier = flash_energy
	_flash_tween = create_tween()
	_flash_tween.tween_property(
		_core_material, "emission_energy_multiplier", core_energy, flash_seconds
	)
