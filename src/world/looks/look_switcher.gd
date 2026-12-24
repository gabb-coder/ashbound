class_name LookSwitcher
extends Node
## Puts the light of the chapter being played (ChapterData.look) in place of
## the sandbox's own, and gives that back as it leaves the tree. The sandbox's
## Environment, Sky and sky material belong to its scene, which free roam uses
## too, so they are never written to: the story wears copies.
##
## The change is made at once, never faded: a sky half way between two is no
## sky. The GroundVeil comes down in the same frame and hides it.

const SUN_GROUP: StringName = &"sun"
const SKY_GROUP: StringName = &"sky"
## Reflection probes that hold what they saw of an earlier light.
const PROBE_GROUP: StringName = &"look_probes"
## What a Look sets in the sky's material, by the name both have for it.
const SKY_TERMS: Array[StringName] = [
	&"perez_a", &"perez_b", &"perez_c", &"perez_d", &"perez_e", &"perez_scale",
	&"sky_irradiance_ratio", &"horizon_band",
]

## The light worn now; null for the sandbox's own.
var _worn: Look
var _sun: DirectionalLight3D
var _air: Atmosphere
## As the sandbox has them.
var _own_air: Environment
var _own_sun_basis: Basis
var _own_sun_color: Color
var _own_sun_energy: float
var _own_haze_density: float


func _ready() -> void:
	_sun = get_tree().get_first_node_in_group(SUN_GROUP) as DirectionalLight3D
	_air = get_tree().get_first_node_in_group(SKY_GROUP) as Atmosphere
	if _sun == null or _air == null:
		push_warning("The story found no sun and sky to change")
		return
	_own_air = _air.environment
	_own_sun_basis = _sun.basis
	_own_sun_color = _sun.light_color
	_own_sun_energy = _sun.light_energy
	_own_haze_density = _air.ground_density
	EventBus.story_step_changed.connect(_on_step_changed)
	wear(_look_of(Story.state.flag(StoryState.CHAPTER)))


func _exit_tree() -> void:
	wear(null)


## The light worn now, or null while it is the sandbox's own.
func get_look() -> Look:
	return _worn


## Puts on `look`, or the sandbox's own light for null.
func wear(look: Look) -> void:
	if look == _worn or not is_instance_valid(_sun) or not is_instance_valid(_air):
		return
	_worn = look
	if look == null:
		_sun.basis = _own_sun_basis
		_sun.light_color = _own_sun_color
		_sun.light_energy = _own_sun_energy
		_air.environment = _own_air
		_air.ground_density = _own_haze_density
	else:
		_sun.basis = sun_basis(look)
		_sun.light_color = look.sun_color
		_sun.light_energy = look.sun_energy
		_air.environment = aired(_own_air, look)
		_air.ground_density = look.haze_density
	_air.refresh()
	_renew_probes()


## Turns a node that faces -Z (a DirectionalLight3D) so that it shines from the
## sun of `look`.
static func sun_basis(look: Look) -> Basis:
	return Basis.from_euler(
		Vector3(deg_to_rad(-look.sun_elevation), PI + deg_to_rad(look.sun_azimuth), 0.0)
	)


## A copy of `own`, its sky's material copied too, with the light of `look`.
static func aired(own: Environment, look: Look) -> Environment:
	var air: Environment = own.duplicate()
	air.fog_light_color = look.haze_color
	air.fog_light_energy = 1.0
	air.fog_sun_scatter = look.haze_sun_scatter
	air.tonemap_exposure = look.exposure
	air.sky = own.sky.duplicate()
	var material: ShaderMaterial = own.sky.sky_material.duplicate()
	for term: StringName in SKY_TERMS:
		material.set_shader_parameter(term, look.get(term))
	air.sky.sky_material = material
	return air


func _look_of(chapter_id: String) -> Look:
	var chapter: ChapterData = ChapterData.named(chapter_id)
	return chapter.look if chapter != null else null


func _on_step_changed(chapter: StringName, _step: StringName) -> void:
	wear(_look_of(chapter))


## A probe that looks once looks again when it is told so anew.
func _renew_probes() -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(PROBE_GROUP):
		var probe: ReflectionProbe = node as ReflectionProbe
		probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
