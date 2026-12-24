class_name LookSwitcher
extends Node
## Puts the light of the chapter being played (ChapterData.look) in place of
## the sandbox's own, and gives that back as it leaves the tree. The sandbox's
## Environment, Sky and sky material belong to its scene, which free roam uses
## too, so they are never written to: the story wears copies.
##
## The change is made at once, never faded: a sky half way between two is no
## sky. The GroundVeil comes down in the same frame and hides it.
##
## While a look is worn the sun is in two parts. The sandbox's lights the world
## as a point, and SkySun shows it in the sky at its real size; it lights
## nothing. In one, with a size, forward_plus loses the shadows over streamed
## ground: it looks for what stands before the sun in a circle that widens with
## the depth of all the land in between, and half of everything is in shadow.

const SUN_GROUP: StringName = &"sun"
const SKY_GROUP: StringName = &"sky"
## Reflection probes that hold what they saw of an earlier light.
const PROBE_GROUP: StringName = &"look_probes"
## What a Look sets in the sky's material, by the name both have for it.
const SKY_TERMS: Array[StringName] = [
	&"perez_a", &"perez_b", &"perez_c", &"perez_d", &"perez_e", &"perez_scale",
	&"sky_irradiance_ratio", &"horizon_band", &"haze_glow_share",
	&"sun_halo", &"sun_halo_reach", &"sun_bloom", &"sun_bloom_reach",
]
## What a Look sets for every surface, a global shader parameter each. What
## the sandbox has is a Look's own default and project.godot's.
const SURFACE_TERMS: Array[StringName] = [&"crack_shine", &"block_gain_linear"]
## What a look changes in the sun.
const SUN_TERMS: Array[StringName] = [
	&"basis", &"light_color", &"light_energy", &"light_angular_distance", &"sky_mode",
]

## The light worn now; null for the sandbox's own.
var _worn: Look
var _sun: DirectionalLight3D
var _air: Atmosphere
## As the sandbox has them.
var _own_sun: Dictionary[StringName, Variant] = {}
var _own_air: Environment
## What every surface was told last: the engine does not say.
var _surfaces: Dictionary[StringName, float] = {}

@onready var _sky_sun: DirectionalLight3D = $SkySun


func _ready() -> void:
	_sun = get_tree().get_first_node_in_group(SUN_GROUP) as DirectionalLight3D
	_air = get_tree().get_first_node_in_group(SKY_GROUP) as Atmosphere
	if _sun == null or _air == null:
		push_warning("The story found no sun and sky to change")
		return
	_own_air = _air.environment
	for term: StringName in SUN_TERMS:
		_own_sun[term] = _sun.get(term)
	EventBus.story_step_changed.connect(_on_step_changed)
	wear(_look_of(Story.state.flag(StoryState.CHAPTER)))


func _exit_tree() -> void:
	wear(null)


## The light worn now, or null while it is the sandbox's own.
func get_look() -> Look:
	return _worn


## What every surface was told by the light worn now, by SURFACE_TERMS; empty
## while none was worn yet.
func get_surfaces() -> Dictionary[StringName, float]:
	return _surfaces


## Puts on `look`, or the sandbox's own light for null.
func wear(look: Look) -> void:
	if look == _worn or not is_instance_valid(_sun) or not is_instance_valid(_air):
		return
	_worn = look
	for term: StringName in SUN_TERMS:
		_sun.set(term, _own_sun[term])
	_air.environment = _own_air
	if look != null:
		_sun.basis = sun_basis(look)
		_sun.light_color = look.sun_color
		_sun.light_energy = look.sun_energy
		for term: StringName in SUN_TERMS:
			_sky_sun.set(term, _sun.get(term))
		_sky_sun.sky_mode = DirectionalLight3D.SKY_MODE_SKY_ONLY
		_sun.light_angular_distance = 0.0
		_sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		_air.environment = aired(_own_air, look)
	_sky_sun.visible = look != null
	var surfaces: Look = look if look != null else Look.new()
	for term: StringName in SURFACE_TERMS:
		_surfaces[term] = surfaces.get(term)
		RenderingServer.global_shader_parameter_set(term, _surfaces[term])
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
