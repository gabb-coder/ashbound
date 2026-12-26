extends GutTest
## Guards the light rules in CLAUDE.md (Realism standard, section 3) on the
## sandbox: one shadow-casting sun plus sky light, no fill lights and no flat
## ambient colour lifting the shadows.

const SANDBOX_SCENE: PackedScene = preload("res://src/world/sandbox.tscn")
## Koschmieder: visibility = 3.912 / extinction (2 % contrast threshold).
const VISIBILITY_FACTOR: float = 3.912
## Smoke haze that still lets depth read at 500 m and hides the ground's edge.
const MIN_VISIBILITY_M: float = 1500.0
const MAX_VISIBILITY_M: float = 6000.0
const INVERSE_SQUARE: float = 2.0
## Sandbox nodes allowed to glow without a light of their own: hot specks.
const GLOWING_NODES: Array[StringName] = [&"AmbientEmbers"]
## Shaders allowed to glow: the ground's hot spots (each under a vent light,
## checked below) and the embers in its cracks.
const GLOWING_SHADERS: Array[String] = ["res://src/world/shaders/ash_ground.gdshader"]

var _sandbox: Node3D


func before_each() -> void:
	WorldOrigin.reset()
	_sandbox = SANDBOX_SCENE.instantiate()
	add_child_autofree(_sandbox)


func after_each() -> void:
	WorldOrigin.reset()


func _environment() -> Environment:
	var holders: Array[Node] = _sandbox.find_children("*", "WorldEnvironment", true, false)
	assert_eq(holders.size(), 1, "the sandbox has one WorldEnvironment")
	return (holders[0] as WorldEnvironment).environment


func test_one_sun_and_it_casts_shadows() -> void:
	var suns: Array[Node] = _sandbox.find_children("*", "DirectionalLight3D", true, false)
	assert_eq(suns.size(), 1, "one directional light: the sun")
	if suns.size() == 1:
		assert_true((suns[0] as DirectionalLight3D).shadow_enabled, "the sun casts shadows")


func test_the_sky_is_the_background() -> void:
	var environment: Environment = _environment()
	assert_eq(environment.background_mode, Environment.BG_SKY)
	assert_not_null(environment.sky)


func test_ambient_light_comes_from_the_sky_only() -> void:
	var environment: Environment = _environment()
	assert_eq(environment.ambient_light_source, Environment.AMBIENT_SOURCE_SKY)
	assert_eq(
		environment.ambient_light_sky_contribution, 1.0,
		"no flat ambient colour mixed into the sky light"
	)


func test_fog_is_on_and_tuned_to_kilometres() -> void:
	var environment: Environment = _environment()
	assert_true(environment.fog_enabled)
	var visibility_m: float = VISIBILITY_FACTOR / environment.fog_density
	assert_between(visibility_m, MIN_VISIBILITY_M, MAX_VISIBILITY_M, "visibility in metres")


func test_no_flat_colour_grading_or_volumetric_glow() -> void:
	var environment: Environment = _environment()
	assert_false(environment.adjustment_enabled, "no contrast or saturation grading")
	assert_false(environment.volumetric_fog_enabled)


## All scenery is drawn on one layer. A vent light with shadows would draw it
## once more for each side of its shadow cube, and lights none of it anyway.
func test_vent_lights_with_shadows_leave_the_scenery_out() -> void:
	var count: int = 0
	for light: OmniLight3D in _sandbox.find_children("*", "OmniLight3D", true, false):
		if light.shadow_enabled:
			count += 1
			assert_eq(light.light_cull_mask & SceneryView.RENDER_LAYER, 0, str(light.get_path()))
			assert_eq(light.shadow_caster_mask & SceneryView.RENDER_LAYER, 0, str(light.get_path()))
			assert_ne(light.light_cull_mask & 1, 0, "the ground stays lit")
	assert_gt(count, 0)


## Each hot spot of the ground has a vent light standing over it, and each
## vent light stands over a hot spot: the glow and the light it casts come as
## a pair. The lights fall off with the inverse square of distance.
func test_every_hot_spot_has_its_light_and_every_light_its_hot_spot() -> void:
	var ground: CSGBox3D = _sandbox.get_node("Ground") as CSGBox3D
	var ground_material: ShaderMaterial = ground.material as ShaderMaterial
	var spots: PackedVector4Array = ground_material.get_shader_parameter(&"hot_spots")
	var spot_count: int = ground_material.get_shader_parameter(&"hot_spot_count")
	var lights: Array[Node] = _sandbox.find_children("*", "OmniLight3D", true, false).filter(
		func(light: Node) -> bool: return light.owner == _sandbox
	)
	assert_gt(spot_count, 0)
	assert_eq(lights.size(), spot_count, "one vent light per hot spot")
	for node: Node in lights:
		var light: OmniLight3D = node as OmniLight3D
		assert_string_starts_with(String(light.get_parent().name), "Vent")
		assert_eq(light.omni_attenuation, INVERSE_SQUARE, "%s falls off as 1/d^2" % light.name)
		assert_true(
			_spot_under(light.global_position, spots, spot_count) >= 0,
			"%s stands over a hot spot of the ground" % light.get_parent().name
		)
	for index: int in spot_count:
		var lit: bool = false
		for node: Node in lights:
			if _spot_under((node as Node3D).global_position, spots, spot_count) == index:
				lit = true
		assert_true(lit, "hot spot %d has a vent light over it" % index)


## Only real light sources glow. In the sandbox's own geometry that is the
## ground (hot ground round the vents and embers in its cracks) and the
## drifting embers (hot specks too small to light anything). Anything else
## that emits, or is drawn unshaded and additive, fails. (The dummies are their
## own scenes, checked with the figures.)
func test_only_real_light_sources_glow() -> void:
	var allowed_seen: Array[String] = []
	for node: Node in _sandbox.find_children("*", "GeometryInstance3D", true, false):
		if node.owner != _sandbox:
			continue
		for material: Material in _materials_of(node as GeometryInstance3D):
			if not _glows(material):
				continue
			var shader_path: String = ""
			if material is ShaderMaterial:
				shader_path = (material as ShaderMaterial).shader.resource_path
			var allowed: bool = GLOWING_NODES.has(node.name) or GLOWING_SHADERS.has(shader_path)
			assert_true(allowed, "%s glows but is not a light source" % node.name)
			if allowed and not allowed_seen.has(String(node.name)):
				allowed_seen.append(String(node.name))
	# The walk must see the real sources, or it is not looking at materials.
	assert_eq(allowed_seen.size(), 2, "found the hot ground and the embers: %s" % [allowed_seen])


func _spot_under(position: Vector3, spots: PackedVector4Array, spot_count: int) -> int:
	for index: int in spot_count:
		var spot: Vector4 = spots[index]
		if Vector2(position.x - spot.x, position.z - spot.y).length() <= spot.z:
			return index
	return -1


func _glows(material: Material) -> bool:
	if material is BaseMaterial3D:
		var base: BaseMaterial3D = material as BaseMaterial3D
		var additive_unshaded: bool = (
			base.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
			and base.blend_mode == BaseMaterial3D.BLEND_MODE_ADD
		)
		return base.emission_enabled or additive_unshaded
	if material is ShaderMaterial and (material as ShaderMaterial).shader != null:
		var code: String = (material as ShaderMaterial).shader.code
		var writes_emission: RegEx = RegEx.create_from_string("\\bEMISSION\\s*\\+?=")
		return writes_emission.search(code) != null or (code.contains("unshaded") and code.contains("blend_add"))
	return false


func _materials_of(node: GeometryInstance3D) -> Array[Material]:
	var found: Array[Material] = []
	for material: Material in [node.material_override, node.material_overlay, node.get(&"material")]:
		if material != null:
			found.append(material)
	var meshes: Array[Mesh] = []
	if node is MeshInstance3D:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance.mesh != null:
			for surface: int in mesh_instance.mesh.get_surface_count():
				var material: Material = mesh_instance.get_active_material(surface)
				if material != null:
					found.append(material)
	if node is GPUParticles3D:
		var particles: GPUParticles3D = node as GPUParticles3D
		for pass_index: int in particles.draw_passes:
			var mesh: Mesh = particles.get_draw_pass_mesh(pass_index)
			if mesh != null:
				meshes.append(mesh)
	for mesh: Mesh in meshes:
		for surface: int in mesh.get_surface_count():
			if mesh.surface_get_material(surface) != null:
				found.append(mesh.surface_get_material(surface))
		if mesh is PrimitiveMesh and (mesh as PrimitiveMesh).material != null:
			found.append((mesh as PrimitiveMesh).material)
	return found
