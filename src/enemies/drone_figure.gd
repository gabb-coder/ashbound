class_name DroneFigure
extends Node3D
## Looks of a practice drone: a glowing core and a health bar that follow its
## health, a flash when it is hit, and a rock away from the hit that settles
## back upright. Cosmetic only: its hitboxes stay where they are.

## How bright a dark core's glass is, against its colour while it burns.
const DEAD_CORE: float = 0.12

## What all but the foot of any drone casts: they are all alike.
static var _shadow: ArrayMesh

@export var healthy_color: Color = Color(1.0, 0.5, 0.12)
@export var hurt_color: Color = Color(1.0, 0.1, 0.06)
@export var core_energy: float = 3.5
## Extra core brightness at the moment of a hit, fading over flash_seconds.
@export var flash_energy: float = 14.0
@export var flash_seconds: float = 0.18
## How the figure rocks when it is hit.
@export var reaction_settings: HitReactionSettings

## Off for one that is a sign on the way rather than something to shoot at.
var shows_health: bool = true:
	set(value):
		shows_health = value
		_health_bar.visible = value and _core_light.visible

var _flash_tween: Tween
var _reaction: HitReaction
## Where the planted parts sit when the figure is upright.
var _planted_rest: Array[Transform3D] = []
## How the whole figure, its foot too, lies over (lean()).
var _lean: Transform3D = Transform3D.IDENTITY

@onready var _core: MeshInstance3D = $Core
## The foot of the stand: it stays on the ground while the rest rocks on it.
@onready var _planted: Array[Node3D] = [$Base, $BaseRing]
@onready var _core_light: OmniLight3D = $CoreLight
@onready var _health_bar: MeshInstance3D = $HealthBar
## Both materials are local to each drone, so one drone's state never shows
## on another.
@onready var _core_material: StandardMaterial3D = _core.get_surface_override_material(0)
@onready var _bar_material: ShaderMaterial = _health_bar.get_surface_override_material(0)


func _ready() -> void:
	_reaction = HitReaction.new(reaction_settings)
	for part: Node3D in _planted:
		_planted_rest.append(part.transform)
	var upper: Array[GeometryInstance3D] = [
		$Stem, $Body, $Collar, $PauldronLeft, $PauldronRight, $Head, $Fin,
	]
	if _shadow == null:
		_shadow = JoinedShadow.joined(upper, self)
	add_child(JoinedShadow.instead_of(upper, _shadow))
	set_process(false)


func _process(delta: float) -> void:
	var tilt: Vector2 = _reaction.step(delta)
	var yaw: float = rotation.y if _lean == Transform3D.IDENTITY else 0.0
	rotation = Vector3(deg_to_rad(tilt.x), yaw, deg_to_rad(tilt.y))
	var upright: Transform3D = Transform3D(basis.inverse(), Vector3.ZERO)
	for index: int in _planted.size():
		_planted[index].transform = upright * _planted_rest[index]
	if _lean != Transform3D.IDENTITY:
		transform = _lean * Transform3D(basis, Vector3.ZERO)
	set_process(not _reaction.is_settled())


## Rocks the figure away from a hit for `amount` damage on `zone`.
## `direction` is the way the round was going, in local (scene) space.
func react_to_hit(amount: float, zone: StringName, direction: Vector3) -> void:
	_reaction.hit(amount, zone, global_basis.inverse() * direction)
	set_process(not _reaction.is_settled())


## Tips the whole figure over, foot and all, on top of how it rocks: `over`
## takes it from standing to where it is now. The identity stands it up.
func lean(over: Transform3D) -> void:
	if over == _lean:
		return
	_lean = over
	if over == Transform3D.IDENTITY:
		transform = Transform3D.IDENTITY
	_process(0.0)


## Whether its core burns and its bar shows. Dark for one that is seen lying
## where it fell.
func set_lit(lit: bool) -> void:
	if not lit and _flash_tween != null:
		_flash_tween.kill()
	_core_material.emission_energy_multiplier = core_energy if lit else 0.0
	if not lit:
		_core_material.albedo_color = _core_material.emission * DEAD_CORE
	_core_light.visible = lit
	_health_bar.visible = lit and shows_health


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
