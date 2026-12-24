extends GutTest
## Every Look is what tools/look/fit_look.py made of its haze, all of it, and
## gives a sky that can be drawn.

const LOOKS: String = "res://src/world/looks"
const NUMBERS: String = "res://tools/look/looks/%s.numbers.json"
## Below this the haze model's sky is not to be trusted, degrees.
const LOWEST_SUN: float = 6.0


func test_a_look_is_what_the_tool_made() -> void:
	for name_: String in _names():
		var look: Look = load("%s/%s.tres" % [LOOKS, name_])
		var made: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NUMBERS % name_))
		for property: Dictionary in look.get_property_list():
			if not property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
				continue
			var term: String = property["name"]
			assert_true(made.has(term), "%s: %s was made by hand" % [name_, term])
			assert_almost_eq(_numbers(look.get(term)), _numbers(made.get(term)), Vector3.ONE * 0.0001, term)


func test_the_sun_is_no_lower_than_the_model_knows() -> void:
	for name_: String in _names():
		assert_gt((load("%s/%s.tres" % [LOOKS, name_]) as Look).sun_elevation, LOWEST_SUN)


func test_the_sky_is_light_everywhere() -> void:
	for name_: String in _names():
		var look: Look = load("%s/%s.tres" % [LOOKS, name_])
		var sun: Vector3 = LookSwitcher.sun_basis(look).z
		var darkest: float = INF
		var brightest: float = 0.0
		for up: int in range(0, 91, 3):
			for round_: int in range(0, 360, 6):
				var way: Vector3 = Vector3.FORWARD.rotated(Vector3.RIGHT, deg_to_rad(up))
				var light: Vector3 = _sky(look, way.rotated(Vector3.UP, deg_to_rad(round_)), sun)
				darkest = minf(darkest, light[light.min_axis_index()])
				brightest = maxf(brightest, light[light.max_axis_index()])
		assert_gt(darkest, 0.02, name_)
		assert_lt(brightest, 100.0, name_)


## The fitted sky of ash_sky.gdshader, for a sun of energy 1.
func _sky(look: Look, way: Vector3, sun: Vector3) -> Vector3:
	var cos_sun: float = way.dot(sun)
	var light: Vector3
	for i: int in 3:
		var horizon: float = 1.0 + look.perez_a[i] * exp(look.perez_b[i] / maxf(way.y, 0.01))
		var round_sun: float = (
			1.0 + look.perez_c[i] * exp(look.perez_d * way.angle_to(sun))
			+ look.perez_e[i] * cos_sun * cos_sun
		)
		light[i] = look.perez_scale[i] * horizon * round_sun
	return light


func _names() -> PackedStringArray:
	var names: PackedStringArray = []
	for file: String in DirAccess.get_files_at(LOOKS):
		if file.get_extension() == "tres":
			names.append(file.get_basename())
	assert_gt(names.size(), 0)
	return names


## A number, a colour or a vector as three numbers.
func _numbers(value: Variant) -> Vector3:
	if value is Color:
		return Vector3(value.r, value.g, value.b)
	if value is Array:
		return Vector3(value[0], value[1], value[2])
	return value if value is Vector3 else Vector3.ONE * float(value)
