extends GutTest
## The haze layer: density from canonical altitude (height fog that survives
## floating-origin shifts) and the sky's haze terms kept equal to the fog's.

const SANDBOX_SCENE: PackedScene = preload("res://src/world/sandbox.tscn")
const GROUND_DENSITY: float = 0.0013
const SCALE_HEIGHT_M: float = 190.0
const EYE_HEIGHT_M: float = 1.7
const SHIFT: Vector3i = Vector3i(512, 37, -512)
const TOLERANCE: float = 1.0e-6

var _atmosphere: Atmosphere


func before_each() -> void:
	WorldOrigin.reset()
	var sandbox: Node3D = SANDBOX_SCENE.instantiate()
	add_child_autofree(sandbox)
	_atmosphere = sandbox.find_children("*", "WorldEnvironment", true, false)[0] as Atmosphere


func after_each() -> void:
	WorldOrigin.reset()


func test_density_falls_by_e_every_scale_height() -> void:
	var at_ground: float = Atmosphere.density_at(0.0, GROUND_DENSITY, 0.0, SCALE_HEIGHT_M)
	var one_up: float = Atmosphere.density_at(SCALE_HEIGHT_M, GROUND_DENSITY, 0.0, SCALE_HEIGHT_M)
	assert_almost_eq(at_ground, GROUND_DENSITY, TOLERANCE)
	assert_almost_eq(one_up, GROUND_DENSITY / exp(1.0), TOLERANCE)


func test_the_sandbox_uses_the_atmosphere_script() -> void:
	assert_not_null(_atmosphere, "the WorldEnvironment is an Atmosphere")


func test_fog_density_follows_the_viewer_canonical_height_across_a_shift() -> void:
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	camera.global_position = Vector3(3.0, EYE_HEIGHT_M, -4.0)
	await wait_process_frames(2)
	var before: float = _atmosphere.environment.fog_density
	assert_almost_eq(before, GROUND_DENSITY, TOLERANCE, "calibrated at standing eye height")
	# The world and the camera move together by -SHIFT, as WorldOrigin does.
	WorldOrigin.offset = SHIFT
	camera.global_position -= Vector3(SHIFT)
	await wait_process_frames(2)
	assert_almost_eq(_atmosphere.environment.fog_density, before, TOLERANCE)


func test_the_haze_thins_as_the_viewer_climbs() -> void:
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	camera.global_position = Vector3(0.0, EYE_HEIGHT_M + SCALE_HEIGHT_M, 0.0)
	await wait_process_frames(2)
	assert_almost_eq(_atmosphere.environment.fog_density, GROUND_DENSITY / exp(1.0), TOLERANCE)


func test_the_sky_draws_the_same_haze_as_the_fog() -> void:
	var environment: Environment = _atmosphere.environment
	var sky: ShaderMaterial = environment.sky.sky_material as ShaderMaterial
	var fog_color: Color = environment.fog_light_color.srgb_to_linear() * environment.fog_light_energy
	var sky_color: Vector3 = sky.get_shader_parameter(Atmosphere.SKY_FOG_COLOR)
	assert_almost_eq(sky_color, Vector3(fog_color.r, fog_color.g, fog_color.b), Vector3.ONE * TOLERANCE)
	assert_almost_eq(
		float(sky.get_shader_parameter(Atmosphere.SKY_SUN_SCATTER)), environment.fog_sun_scatter, TOLERANCE
	)
	assert_almost_eq(
		float(sky.get_shader_parameter(Atmosphere.SKY_EXTINCTION)), environment.fog_density, TOLERANCE
	)


func test_the_sky_shader_declares_every_haze_uniform_the_atmosphere_writes() -> void:
	# A ShaderMaterial stores any parameter name, declared or not, so check the
	# shader itself: a renamed uniform would otherwise leave the sky behind.
	var sky: ShaderMaterial = _atmosphere.environment.sky.sky_material as ShaderMaterial
	var declared: Array[StringName] = []
	for uniform: Dictionary in sky.shader.get_shader_uniform_list():
		declared.append(StringName(uniform["name"]))
	for name: StringName in [Atmosphere.SKY_FOG_COLOR, Atmosphere.SKY_SUN_SCATTER, Atmosphere.SKY_EXTINCTION]:
		assert_has(declared, name, "ash_sky.gdshader declares %s" % name)


func test_the_sky_follows_the_haze_when_the_viewer_climbs() -> void:
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	camera.global_position = Vector3(0.0, EYE_HEIGHT_M + SCALE_HEIGHT_M, 0.0)
	await wait_process_frames(2)
	var sky: ShaderMaterial = _atmosphere.environment.sky.sky_material as ShaderMaterial
	assert_almost_eq(float(sky.get_shader_parameter(Atmosphere.SKY_EXTINCTION)), GROUND_DENSITY / exp(1.0), TOLERANCE)
