extends GutTest
## The light of a chapter is worn over the sandbox's own and leaves nothing of
## itself behind: free roam has the same Environment, sky and sun afterwards.

const SANDBOX: PackedScene = preload("res://src/world/sandbox.tscn")
const SWITCHER: PackedScene = preload("res://src/world/looks/look_switcher.tscn")
const LOOK: Look = preload("res://src/world/looks/red_dusk.tres")

var _sandbox: Node3D
var _air: Atmosphere
var _sun: DirectionalLight3D
var _switcher: LookSwitcher


func before_each() -> void:
	WorldOrigin.reset()
	_sandbox = SANDBOX.instantiate()
	add_child_autofree(_sandbox)
	_air = _sandbox.get_node("WorldEnvironment")
	_sun = _sandbox.get_node("Sun")


func test_free_roam_has_its_own_light_back_untouched() -> void:
	var environment: Environment = _air.environment
	var before: Dictionary = _everything()
	_add_switcher()
	_switcher.wear(LOOK)
	assert_ne(_air.environment, environment, "a copy is worn")
	assert_ne(_air.environment.sky, environment.sky)
	assert_ne(_air.environment.sky.sky_material, environment.sky.sky_material)
	_sandbox.remove_child(_switcher)
	assert_eq(_air.environment, environment, "the very same object")
	var after: Dictionary = _everything()
	for part: String in before:
		assert_eq(after[part], before[part], part)


func test_a_look_is_worn_whole() -> void:
	_add_switcher()
	_switcher.wear(LOOK)
	var towards_sun: Vector3 = _sun.basis.z
	assert_almost_eq(rad_to_deg(asin(towards_sun.y)), LOOK.sun_elevation, 0.01)
	assert_almost_eq(rad_to_deg(atan2(-towards_sun.x, -towards_sun.z)), LOOK.sun_azimuth, 0.01, "west of north")
	assert_eq(_sun.light_color, LOOK.sun_color)
	assert_almost_eq(_sun.light_energy, LOOK.sun_energy, 0.0001)
	assert_true(_sun.shadow_enabled)
	assert_eq(_air.environment.fog_light_color, LOOK.haze_color)
	assert_almost_eq(_air.environment.tonemap_exposure, LOOK.exposure, 0.0001)
	var sky: ShaderMaterial = _air.environment.sky.sky_material
	for term: StringName in LookSwitcher.SKY_TERMS:
		assert_eq(sky.get_shader_parameter(term), LOOK.get(term), term)
	var haze: Color = LOOK.haze_color.srgb_to_linear()
	assert_almost_eq(
		sky.get_shader_parameter(Atmosphere.SKY_FOG_COLOR) as Vector3,
		Vector3(haze.r, haze.g, haze.b), Vector3.ONE * 0.0001, "the horizon has the colour of the haze"
	)


func test_what_every_surface_is_told_is_taken_back() -> void:
	_add_switcher()
	_switcher.wear(LOOK)
	assert_lt(LOOK.crack_shine, 0.5, "the floor of a crack does not shine")
	assert_eq(LOOK.block_gain_linear, 1.0, "a block is as dark in the browser")
	for term: StringName in LookSwitcher.SURFACE_TERMS:
		assert_eq(_switcher.get_surfaces()[term], LOOK.get(term), term)
	_sandbox.remove_child(_switcher)
	for term: StringName in LookSwitcher.SURFACE_TERMS:
		var own: Dictionary = ProjectSettings.get_setting("shader_globals/%s" % term)
		assert_eq(_switcher.get_surfaces()[term], own["value"], "%s is free roam's again" % term)
		assert_eq((Look.new()).get(term), own["value"], "%s: a Look asks for nothing by itself" % term)


func test_the_surfaces_do_as_they_are_told() -> void:
	for told: Array in [
		["terrain_tile", "mix(1.0, crack_shine, ground.crack)"], ["ash_ground", "mix(1.0, crack_shine, ground.crack)"],
		["panel_block", "pow(gain, vec3(1.0 / 2.2)), block_gain_linear)"],
	]:
		var shader: Shader = load("res://src/world/shaders/%s.gdshader" % told[0])
		assert_string_contains(shader.code, told[1])


func test_only_a_look_draws_the_glow_the_browser_leaves_out() -> void:
	var sky: ShaderMaterial = _air.environment.sky.sky_material
	for term: StringName in [&"haze_glow_share", &"sun_halo", &"sun_bloom"]:
		var own: Variant = sky.get_shader_parameter(term)
		assert_true(own == null or own == 0.0, "free roam has none of %s" % term)
		assert_gt(LOOK.get(term), 0.0, term)


func test_the_sun_of_a_look_is_lit_as_a_point_and_seen_at_its_size() -> void:
	var size: float = _sun.light_angular_distance
	assert_gt(size, 0.0)
	_add_switcher()
	_switcher.wear(LOOK)
	var seen: DirectionalLight3D = _switcher.get_node("SkySun")
	assert_eq(_sun.light_angular_distance, 0.0, "or forward_plus loses its shadows")
	assert_eq(_sun.sky_mode, DirectionalLight3D.SKY_MODE_LIGHT_ONLY)
	assert_eq(seen.sky_mode, DirectionalLight3D.SKY_MODE_SKY_ONLY, "it lights nothing")
	assert_true(seen.visible)
	assert_eq(seen.light_angular_distance, size)
	assert_eq(seen.basis, _sun.basis)
	assert_eq(seen.light_color, _sun.light_color)
	assert_eq(seen.light_energy, _sun.light_energy)
	_switcher.wear(null)
	assert_false(seen.visible, "one sun in the sky")
	assert_eq(_sun.light_angular_distance, size)
	assert_eq(_sun.sky_mode, DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY)


func test_it_wears_what_the_chapter_says_as_the_chapter_changes() -> void:
	_add_switcher()
	assert_null(_switcher.get_look())
	EventBus.story_step_changed.emit(&"ch2", &"walk_out")
	assert_eq(_switcher.get_look(), LOOK, "in the same frame")
	var worn: Environment = _air.environment
	EventBus.story_step_changed.emit(&"ch2", &"fallen_man")
	assert_eq(_air.environment, worn, "and is left alone by a step")
	EventBus.story_step_changed.emit(&"ch1", &"brief")
	assert_null(_switcher.get_look(), "Chapter 1 is played in the sandbox's own light")


## Free roam comes with no light but one.
func test_the_sandbox_has_one_sun_and_one_sky_to_find() -> void:
	assert_eq(get_tree().get_nodes_in_group(LookSwitcher.SUN_GROUP), [_sun] as Array[Node])
	assert_eq(get_tree().get_nodes_in_group(LookSwitcher.SKY_GROUP), [_air] as Array[Node])


func _add_switcher() -> void:
	_switcher = SWITCHER.instantiate()
	_sandbox.add_child(_switcher)
	autoqfree(_switcher)


## All that a look could have changed.
func _everything() -> Dictionary:
	_air.refresh()
	var all: Dictionary = {}
	for owner_: Object in [_air, _air.environment, _air.environment.sky, _sun]:
		for property: Dictionary in owner_.get_property_list():
			if property["usage"] & PROPERTY_USAGE_STORAGE:
				all["%s.%s" % [owner_.get_class(), property["name"]]] = owner_.get(property["name"])
	var material: ShaderMaterial = _air.environment.sky.sky_material
	for uniform: Dictionary in material.shader.get_shader_uniform_list():
		all["sky.%s" % uniform["name"]] = material.get_shader_parameter(uniform["name"])
	return all
