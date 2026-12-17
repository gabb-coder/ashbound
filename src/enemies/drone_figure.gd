class_name DroneFigure
extends Node3D
## Looks of a practice drone: a glowing core and a health bar that follow its
## health, a flash when it is hit, and a rock away from the hit that settles
## back upright. Cosmetic only: its hitboxes stay where they are.

@export var healthy_color: Color = Color(1.0, 0.5, 0.12)
@export var hurt_color: Color = Color(1.0, 0.1, 0.06)
@export var core_energy: float = 3.5
## Extra core brightness at the moment of a hit, fading over flash_seconds.
@export var flash_energy: float = 14.0
@export var flash_seconds: float = 0.18
## How the figure rocks when it is hit.
@export var reaction_settings: HitReactionSettings

var _flash_tween: Tween
var _reaction: HitReaction
## Where the planted parts sit when the figure is upright.
var _planted_rest: Array[Transform3D] = []

@onready var _core: MeshInstance3D = $Core
## The foot of the stand: it stays on the ground while the rest rocks on it.
@onready var _planted: Array[Node3D] = [$Base, $BaseRing]
@onready var _health_bar: MeshInstance3D = $HealthBar
## Both materials are local to each drone, so one drone's state never shows
## on another.
@onready var _core_material: StandardMaterial3D = _core.get_surface_override_material(0)
@onready var _bar_material: ShaderMaterial = _health_bar.get_surface_override_material(0)


func _ready() -> void:
	_reaction = HitReaction.new(reaction_settings)
	for part: Node3D in _planted:
		_planted_rest.append(part.transform)
	set_process(false)


func _process(delta: float) -> void:
	var tilt: Vector2 = _reaction.step(delta)
	rotation = Vector3(deg_to_rad(tilt.x), rotation.y, deg_to_rad(tilt.y))
	var upright: Transform3D = Transform3D(basis.inverse(), Vector3.ZERO)
	for index: int in _planted.size():
		_planted[index].transform = upright * _planted_rest[index]
	set_process(not _reaction.is_settled())


## Rocks the figure away from a hit for `amount` damage on `zone`.
## `direction` is the way the round was going, in local (scene) space.
func react_to_hit(amount: float, zone: StringName, direction: Vector3) -> void:
	_reaction.hit(amount, zone, global_basis.inverse() * direction)
	set_process(not _reaction.is_settled())


## Tilt away from upright, degrees.
func get_tilt_degrees() -> float:
	return rad_to_deg(Vector2(rotation.x, rotation.z).length())


func is_staggered() -> bool:
	return _reaction.is_staggered()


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
