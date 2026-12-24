class_name Atmosphere
extends WorldEnvironment
## Keeps the haze in one piece.
##
## Height fog: the smoke layer thins with altitude (density falls by e every
## scale_height_m), so the depth fog's density is set from the viewer's
## canonical altitude. The engine's own fog_height is not used: it fogs by
## height alone, at any distance, and lives in engine space, so it would move
## with every floating-origin shift. Within one view the density is taken at
## the viewer's height. The true mean along a line of sight differs by about
## 8 % where the ground looked at is 30 m higher or lower, 14 % at 50 m, which
## is as much as most hills rise over the ground round them.
##
## Horizon: the sky shader draws the haze at the horizon from the same numbers
## as the fog (colour, sun scatter, density), so they are copied from this
## Environment rather than kept twice by hand.

const SKY_FOG_COLOR: StringName = &"fog_color_linear"
const SKY_SUN_SCATTER: StringName = &"fog_sun_scatter"
const SKY_EXTINCTION: StringName = &"haze_extinction"
## Smallest relative density change passed to the Environment: far below what
## shows (1e-6 is 0.2 mm of climb) but above float rounding, so a still viewer
## does not reset the fog every frame.
const FOG_RELATIVE_STEP: float = 1e-6

## Haze extinction at the reference height, 1/m. Visibility is 3.912 / density
## (0.0013 /m gives 3 km; with scale_height_m that is smoke of optical depth
## 0.25, the sky shader's design point).
@export var ground_density: float = 0.0013
## Canonical height (m) at which the extinction is ground_density: standing
## eye height over the sandbox ground, where the fog was calibrated.
@export var reference_height_m: float = 1.7
## Height over which the haze thins by a factor of e, metres.
@export var scale_height_m: float = 190.0
## Relative density change below which the sky's radiance map is left alone
## (re-rendering it costs a few frames of sky updates; 0.1 is about 19 m of
## climb at a 190 m scale height).
@export var sky_update_tolerance: float = 0.1

var _sky_density: float = -1.0


## Haze extinction (1/m) at a canonical height, for an exponential layer.
static func density_at(height_m: float, ground: float, reference_m: float, scale_m: float) -> float:
	return ground * exp(-(height_m - reference_m) / scale_m)


func _ready() -> void:
	_apply(_viewer_height())


func _process(_delta: float) -> void:
	_apply(_viewer_height())


## Works the haze out afresh and gives it to the sky, for whoever has put
## another Environment in: the sky is else left alone while the density stays.
func refresh() -> void:
	_sky_density = -1.0
	_apply(_viewer_height())


## Canonical altitude of whichever camera is in use (metres).
func _viewer_height() -> float:
	if not is_inside_tree():
		return reference_height_m
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return reference_height_m
	return WorldOrigin.to_world(camera.global_position).y


func _apply(height_m: float) -> void:
	if environment == null:
		return
	var density: float = density_at(height_m, ground_density, reference_height_m, scale_height_m)
	if absf(environment.fog_density - density) > FOG_RELATIVE_STEP * density:
		environment.fog_density = density
	if absf(density - _sky_density) > sky_update_tolerance * density:
		_sky_density = density
		_copy_haze_to_sky(density)


func _copy_haze_to_sky(density: float) -> void:
	if environment.sky == null:
		return
	var sky_material: ShaderMaterial = environment.sky.sky_material as ShaderMaterial
	if sky_material == null:
		return
	var fog_color: Color = environment.fog_light_color.srgb_to_linear() * environment.fog_light_energy
	sky_material.set_shader_parameter(SKY_FOG_COLOR, Vector3(fog_color.r, fog_color.g, fog_color.b))
	sky_material.set_shader_parameter(SKY_SUN_SCATTER, environment.fog_sun_scatter)
	sky_material.set_shader_parameter(SKY_EXTINCTION, density)
