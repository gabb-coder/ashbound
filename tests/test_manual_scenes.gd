extends GutTest
## The scenes and scripts run by hand (tests/manual) are in no other test: a
## change elsewhere, or a merge, that breaks one is found out here and not when
## it is needed.

const FOLDER: String = "res://tests/manual"


func _files(ending: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for file: String in DirAccess.get_files_at(FOLDER):
		if file.ends_with(ending):
			found.append(FOLDER.path_join(file))
	return found


func test_every_script_can_be_read() -> void:
	var scripts: PackedStringArray = _files(".gd")
	assert_gt(scripts.size(), 0)
	for path: String in scripts:
		var script: GDScript = load(path) as GDScript
		assert_true(script != null and script.can_instantiate(), "%s has errors" % path)


func test_every_scene_can_be_loaded_with_its_script() -> void:
	var scenes: PackedStringArray = _files(".tscn")
	assert_gt(scenes.size(), 0)
	for path: String in scenes:
		var scene: PackedScene = load(path) as PackedScene
		assert_not_null(scene, path)
		if scene == null:
			continue
		assert_true(scene.can_instantiate(), path)
		var state: SceneState = scene.get_state()
		for index: int in state.get_node_property_count(0):
			if state.get_node_property_name(0, index) != &"script":
				continue
			var script: GDScript = state.get_node_property_value(0, index) as GDScript
			assert_true(script != null and script.can_instantiate(), "%s has a script with errors" % path)
