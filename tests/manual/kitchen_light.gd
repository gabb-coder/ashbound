extends Node3D
## Pictures of Cold Acre's kitchen in red dusk, in plain boxes on flat ground,
## with and without the ReflectionProbe that keeps the sky's light out of it.
## Needs a display:
##
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --resolution 960x540 \
##     --rendering-method gl_compatibility res://tests/manual/kitchen_light.tscn \
##     -- --pictures=/tmp/pictures \
##     [--probe=none|sees|colour] [--energy=0.2] [--skin] [--sandbox] [--later]
##
## --probe=sees takes the room's light from what the probe sees; colour takes it
## from one dim colour of --energy. --skin puts the outside of the roof on a
## visual layer the probe leaves alone. --sandbox keeps the sandbox's light.
## --later lets the probe see that one first: the pictures must be the same.

const LEVEL: PackedScene = preload("res://src/world/sandbox.tscn")
const SOLIDS: PackedScene = preload("res://src/world/story/cold_acre_solids.tscn")
const SWITCHER: PackedScene = preload("res://src/world/looks/look_switcher.tscn")
const LOOK: Look = preload("res://src/world/looks/red_dusk.tres")
const EYE: float = 1.62
const WARM_FRAMES: int = 12
## The probe draws one side of its box a frame.
const PROBE_FRAMES: int = 40
## Name, from and to (farm frame, m).
const VIEWS: Array[Array] = [
	["hooks", Vector3(9.4, EYE + 0.12, -5.6), Vector3(16, 1.3, -8.4)],
	["way_out", Vector3(15.0, EYE + 0.12, -9.0), Vector3(7.0, 1.2, -5.6)],
	["north_door", Vector3(14.5, EYE + 0.12, -5.8), Vector3(9.8, 1.2, -11)],
	["from_yard", Vector3(1.5, EYE, -4.0), Vector3(14, 1.2, -7.4)],
	["from_lane", Vector3(8.5, EYE, -16.0), Vector3(11.5, 1.2, -8)],
	["bedroom", Vector3(18.5, EYE + 0.12, -5.6), Vector3(12, 1.0, -7)],
]
## The visual layer of what the probe must leave alone.
const OUTSIDE: int = 1 << 19
const COLOURS: Dictionary[StringName, Color] = {
	&"stone": Color(0.52, 0.5, 0.47), &"wood": Color(0.42, 0.34, 0.26),
	&"tile": Color(0.42, 0.25, 0.19), &"tin": Color(0.45, 0.5, 0.54),
}

var _options: Dictionary[String, String] = {}


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		_options[argument.get_slice("=", 0).trim_prefix("--")] = argument.get_slice("=", 1)
	_lay_out()
	var kind: String = _options.get("probe", "colour")
	if kind != "none":
		_add_probe(kind)
	var camera: Camera3D = Camera3D.new()
	camera.fov = 75.0
	add_child(camera)
	camera.make_current()
	camera.look_at_from_position(VIEWS[0][1], VIEWS[0][2])
	var switcher: LookSwitcher = SWITCHER.instantiate()
	add_child(switcher)
	if _options.has("later"):
		for frame: int in PROBE_FRAMES:
			await get_tree().process_frame
	switcher.wear(null if _options.has("sandbox") else LOOK)
	for frame: int in PROBE_FRAMES:
		await get_tree().process_frame
	for view: Array in VIEWS:
		camera.look_at_from_position(view[1], view[2])
		for frame: int in WARM_FRAMES:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path: String = "%s/%s_%s.png" % [_options["pictures"], view[0], kind]
		get_viewport().get_texture().get_image().save_png(path)
		print("kitchen_light: ", path)
	get_tree().quit()


func _lay_out() -> void:
	var level: Node = LEVEL.instantiate()
	for path: NodePath in [^"WorldEnvironment", ^"Sun", ^"Ground"] as Array[NodePath]:
		var part: Node = level.get_node(path)
		level.remove_child(part)
		part.owner = null
		add_child(part)
	level.free()
	($Ground as Node3D).position.z = 0.0
	var solids: Node3D = SOLIDS.instantiate()
	add_child(solids)
	for holder: Node in solids.find_children("*", "CollisionShape3D", true, false):
		var box: BoxShape3D = (holder as CollisionShape3D).shape as BoxShape3D
		if box == null:
			continue
		var mesh: BoxMesh = BoxMesh.new()
		mesh.size = box.size
		var paint: StandardMaterial3D = StandardMaterial3D.new()
		paint.albedo_color = COLOURS[SurfaceMaterial.of(holder.get_parent()).id]
		paint.roughness = 0.85
		mesh.material = paint
		var figure: MeshInstance3D = MeshInstance3D.new()
		figure.mesh = mesh
		holder.add_child(figure)
		if holder.get_parent().name == &"Roof" and _options.has("skin"):
			# The outside of the roof is not in the room, though the probe's box,
			# which has no slopes, reaches past it.
			figure.layers = OUTSIDE
			var boards: MeshInstance3D = figure.duplicate()
			boards.mesh = mesh.duplicate()
			(boards.mesh as BoxMesh).size = Vector3(box.size.x, 0.03, box.size.z)
			boards.position.y = -box.size.y * 0.5 - 0.02
			boards.layers = 1
			holder.add_child(boards)


## The room from the middle of its walls, up to under the ridge.
func _add_probe(kind: String) -> void:
	var probe: ReflectionProbe = ReflectionProbe.new()
	# The outer faces of its walls stay just outside, the inner ones are further
	# in than the blend.
	var room: AABB = AABB(Vector3(8.05, 0.01, -11.45), Vector3(8.06, 5.4, 6.9))
	probe.position = room.get_center()
	probe.size = room.size
	probe.origin_offset = Vector3(12.0, 1.7, -7.0) - room.get_center()
	probe.interior = true
	if _options.has("skin"):
		probe.reflection_mask &= ~OUTSIDE
	probe.box_projection = true
	probe.enable_shadows = true
	probe.max_distance = 30.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.blend_distance = float(_options.get("blend", "0.1"))
	if kind == "colour":
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		probe.ambient_color = Color(1.0, 0.8, 0.62)
		probe.ambient_color_energy = float(_options.get("energy", "0.2"))
	elif kind == "sees":
		probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	probe.add_to_group(LookSwitcher.PROBE_GROUP)
	add_child(probe)
