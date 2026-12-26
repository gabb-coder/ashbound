extends SceneTree
## Makes the engine's own files of what build_scatter.py wrote: one mesh of one
## surface each, without a material, for ScatterKit gives it one. Usage, from
## the project's folder:
##   godot --headless --path . -s tools/models/pack_scatter.gd -- <json folder> assets/models/scenery


func _initialize() -> void:
	var given: PackedStringArray = OS.get_cmdline_user_args()
	var bytes: int = 0
	for file: String in DirAccess.get_files_at(given[0]):
		if file.get_extension() != "json":
			continue
		var made: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(given[0].path_join(file)))
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(made))
		var path: String = "res://".path_join(given[1]).path_join(file.get_basename() + ".res")
		var error: int = ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			push_error("%s: %s" % [path, error_string(error)])
		bytes += FileAccess.get_file_as_bytes(path).size()
	print("pack_scatter: %d KB" % (bytes / 1024))
	quit()


func _arrays(made: Dictionary) -> Array:
	var surface: Array = []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = _threes(made["points"])
	surface[Mesh.ARRAY_NORMAL] = _threes(made["normals"])
	var tangents: PackedFloat32Array = PackedFloat32Array()
	for one: Vector3 in _threes(made["tangents"]):
		tangents.append_array([one.x, one.y, one.z, 1.0])
	surface[Mesh.ARRAY_TANGENT] = tangents
	surface[Mesh.ARRAY_TEX_UV] = _twos(made["uvs"])
	surface[Mesh.ARRAY_TEX_UV2] = _twos(made["uv2s"])
	var colors: PackedColorArray = PackedColorArray()
	var parts: Array = made["colors"]
	for index: int in range(0, parts.size(), 4):
		colors.append(Color(parts[index], parts[index + 1], parts[index + 2], parts[index + 3]))
	surface[Mesh.ARRAY_COLOR] = colors
	# The engine's front is the side its corners go round clockwise.
	var corners: PackedInt32Array = PackedInt32Array(made["triangles"])
	for index: int in range(0, corners.size(), 3):
		var second: int = corners[index + 1]
		corners[index + 1] = corners[index + 2]
		corners[index + 2] = second
	surface[Mesh.ARRAY_INDEX] = corners
	return surface


func _threes(numbers: Array) -> PackedVector3Array:
	var made: PackedVector3Array = PackedVector3Array()
	for index: int in range(0, numbers.size(), 3):
		made.append(Vector3(numbers[index], numbers[index + 1], numbers[index + 2]))
	return made


func _twos(numbers: Array) -> PackedVector2Array:
	var made: PackedVector2Array = PackedVector2Array()
	for index: int in range(0, numbers.size(), 2):
		made.append(Vector2(numbers[index], numbers[index + 1]))
	return made
