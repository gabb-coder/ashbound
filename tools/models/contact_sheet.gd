extends Node3D
## Pictures of the scatter's figures on the yard's floor, in the game's own
## light. It needs a screen (xvfb-run will do):
##   godot --path . --rendering-method forward_plus -s tools/models/contact_boot.gd -- <list>
## Each line of the text file <list> is a picture:
##   <picture.png> look=yard|dusk row=<figure[:level[:size]]>,... [from=x,y,z] [to=x,y,z]
##     [fov=40] [apart=4] [turn=degrees] [dye=r,g,b,burn] [man=0]
## `level` is near, mid, far or proxy; what casts the shadow is always the
## proxy, as in the game. `from` and `to` are beside the middle of the row.

const FIRST_FRAMES: int = 24
const FRAMES: int = 8
const MIDDLE: Vector3 = Vector3(0.0, 0.0, 60.0)
## A man to go by: half his width and his height, m.
const MAN: Vector2 = Vector2(0.28, 1.8)
const RANDOM: float = 0.37

var _given: Dictionary = {}
var _light: LookSwitcher
var _camera: Camera3D = Camera3D.new()
var _row: Node3D


func _ready() -> void:
	GameState.ground_seed = 4871
	add_child((load("res://src/world/sandbox.tscn") as PackedScene).instantiate())
	_light = (load("res://src/world/looks/look_switcher.tscn") as PackedScene).instantiate()
	add_child(_light)
	add_child(_camera)
	_camera.make_current()
	var frames: int = FIRST_FRAMES
	for line: String in FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]).split("\n", false):
		await _take(line.split(" ", false), frames)
		frames = FRAMES
	get_tree().quit()


func _take(words: PackedStringArray, frames: int) -> void:
	_given.clear()
	for word: String in words.slice(1):
		_given[word.get_slice("=", 0)] = word.get_slice("=", 1)
	_light.wear(load("res://src/world/looks/red_dusk.tres") if _given.get("look") == "dusk" else null)
	if _row != null:
		_row.free()
	_row = Node3D.new()
	add_child(_row)
	_put_down()
	_camera.fov = float(_given.get("fov", "40"))
	_camera.look_at_from_position(
		MIDDLE + _vector("from", Vector3(0.0, 1.7, 16.0)), MIDDLE + _vector("to", Vector3.UP * 3.5))
	RenderingServer.global_shader_parameter_set(
		&"terrain_eye", Vector2(_camera.position.x, _camera.position.z))
	for frame: int in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(words[0])


func _put_down() -> void:
	var row: PackedStringArray = str(_given.get("row", "")).split(",")
	var apart: float = float(_given.get("apart", "4"))
	var dye: PackedFloat64Array = str(_given.get("dye", "1,1,1,1")).split_floats(",")
	var turn: Basis = Basis(Vector3.UP, deg_to_rad(float(_given.get("turn", "0"))))
	for index: int in row.size():
		var parts: PackedStringArray = (row[index] + ":near:3").split(":")
		var figure: StringName = parts[0]
		var level: StringName = parts[1]
		var look: ScatterLook = ScatterKit.look(figure, false)
		var at: Vector3 = MIDDLE + Vector3((index - (row.size() - 1) * 0.5) * apart, 0.0, 0.0)
		var size: int = int(parts[2]) if parts[2].is_valid_int() else 3
		var stands: Transform3D = Transform3D(turn * ScatterKit.scale_of(figure, size), at)
		var color: Color = Color(dye[0], dye[1], dye[2], dye[3])
		_one(look.get(level), look.material, stands, false, color)
		if look.proxy != null and level != &"proxy":
			_one(look.proxy, look.material, stands, true, color)
	if _given.get("man", "1") == "1":
		var man: MeshInstance3D = MeshInstance3D.new()
		var body: CapsuleMesh = CapsuleMesh.new()
		body.radius = MAN.x
		body.height = MAN.y
		man.mesh = body
		man.position = MIDDLE + Vector3(-(row.size() + 0.35) * 0.5 * apart, MAN.y * 0.5, 0.0)
		_row.add_child(man)


func _one(mesh: Mesh, id: StringName, stands: Transform3D, is_shadow: bool, color: Color) -> void:
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = 1
	many.set_instance_transform(0, stands)
	many.set_instance_color(0, color)
	many.set_instance_custom_data(0, Color(0.0, RANDOM, 0.0, 0.0))
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = SceneryMaterials.of(id)
	node.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if is_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	_row.add_child(node)


func _vector(key: String, otherwise: Vector3) -> Vector3:
	if not _given.has(key):
		return otherwise
	var parts: PackedFloat64Array = str(_given[key]).split_floats(",")
	return Vector3(parts[0], parts[1], parts[2])
