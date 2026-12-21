extends GutTest
## Every project shader must compile. GUT does not fail on a SHADER ERROR line
## by itself, so a broken shader would only show up in the shell smokes.
##
## The headless (dummy) renderer parses shader code when it is set: a shader
## that fails to compile reports no uniforms at all. Each shader is compiled
## again here with one extra sentinel uniform appended, so a shader that
## declares no uniforms of its own is still checked. The dummy renderer does
## not check global uniforms against the project, so those are checked by
## name against the [shader_globals] section of project.godot.

const SHADER_ROOT: String = "res://src"
const SENTINEL: String = "compile_check_sentinel"
## Groups: 1 qualifier, 2 type, 3 name, 4 the rest of the declaration.
const DECLARATION_PATTERN: String = \
	"(?m)^\\s*(global\\s+|instance\\s+)?uniform\\s+(?:\\w+\\s+)*?(\\w+)\\s+(\\w+)\\s*([^;]*);"
## Uniforms with these hints are filled by the renderer and are never listed
## as material parameters.
const INTERNAL_HINTS: Array[String] = [
	"hint_screen_texture", "hint_depth_texture", "hint_normal_roughness_texture",
]


func test_every_shader_compiles() -> void:
	var paths: PackedStringArray = _shader_paths(SHADER_ROOT)
	assert_gt(paths.size(), 0, "no shaders found under %s" % SHADER_ROOT)
	for path: String in paths:
		var source: String = FileAccess.get_file_as_string(path)
		var probe := Shader.new()
		probe.code = source + "\nuniform float %s;\n" % SENTINEL
		var names: PackedStringArray = _uniform_names(probe)
		assert_has(names, SENTINEL, "%s does not compile" % path)
		for declared: String in _declared_uniforms(source, ""):
			assert_has(names, declared, "%s: uniform %s is missing" % [path, declared])


func test_global_uniforms_are_declared_in_project() -> void:
	for path: String in _shader_paths(SHADER_ROOT):
		var source: String = FileAccess.get_file_as_string(path)
		for global_name: String in _declared_uniforms(source, "global"):
			assert_true(
				ProjectSettings.has_setting("shader_globals/" + global_name),
				"%s uses global uniform %s, which project.godot does not declare"
				% [path, global_name]
			)


func _uniform_names(shader: Shader) -> PackedStringArray:
	var names: PackedStringArray = []
	for uniform: Dictionary in shader.get_shader_uniform_list():
		names.append(String(uniform["name"]))
	return names


## Names of the uniforms the source declares with the given qualifier
## ("" for plain uniforms, "global" or "instance").
func _declared_uniforms(source: String, qualifier: String) -> PackedStringArray:
	var pattern := RegEx.new()
	pattern.compile(DECLARATION_PATTERN)
	var names: PackedStringArray = []
	for found: RegExMatch in pattern.search_all(_strip_comments(source)):
		if found.get_string(1).strip_edges() != qualifier:
			continue
		var internal: bool = INTERNAL_HINTS.any(
			func(hint: String) -> bool: return found.get_string(4).contains(hint)
		)
		if not internal:
			names.append(found.get_string(3))
	return names


func _strip_comments(source: String) -> String:
	var block := RegEx.new()
	block.compile("(?s)/\\*.*?\\*/")
	var line := RegEx.new()
	line.compile("//[^\\n]*")
	return line.sub(block.sub(source, "", true), "", true)


func _shader_paths(root: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var dir: DirAccess = DirAccess.open(root)
	if dir == null:
		return found
	for file_name: String in dir.get_files():
		if file_name.get_extension() == "gdshader":
			found.append(root.path_join(file_name))
	for sub_dir: String in dir.get_directories():
		found.append_array(_shader_paths(root.path_join(sub_dir)))
	return found
