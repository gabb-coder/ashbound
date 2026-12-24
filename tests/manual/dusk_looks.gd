extends Node3D
## Pictures of Chapter 2's light over the story's own land, with nobody in it:
## towards the sun, away from it and across it, from the places of the walk.
## Needs a display:
##
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --resolution 960x540 \
##     --rendering-method gl_compatibility res://tests/manual/dusk_looks.tscn \
##     -- --pictures=/tmp/pictures [--only=start,ledge] [--boxes] [--draft] \
##     [--try="as_is|today|dim:exposure=1.0;haze_color=Color(0.8, 0.6, 0.4)"]
##
## --try takes every picture once with each of these lights: a name, and what is
## changed in the Look ("from" is another Look's file), or for good in the sun
## itself ("sun.shadow_blur=0.5"). "today" is the sandbox's
## own light. --boxes draws the farm's solids as plain boxes, for as long as the
## farm has nothing else to show.

const SOLIDS: PackedScene = preload("res://src/world/story/cold_acre_solids.tscn")
const PLACES: ChapterPlaces = preload("res://src/story/content/ch2/places.tres")
const LOOK: Look = preload("res://src/world/looks/red_dusk.tres")
const EYE: float = 1.62
const VIEW_DEGREES: float = 75.0
const TODAY: String = "today"
const SUN: String = "sun."
## The ambient light follows the sky over some frames, a probe over more.
const WARM_FRAMES: int = 10
const PROBE_FRAMES: int = 30
const LONGEST_WAIT: float = 90.0
const FAR: float = 100.0
## Name, place, step aside from it (m), and where to look: another place, or
## degrees west of north and degrees up.
const VIEWS: Array[Array] = [
	["start", &"man.one", Vector3(47, 0, 62), &"man.two"],
	["start_back", &"man.one", Vector3(47, 0, 62), Vector2(-150, 0)],
	["one_sun", &"man.one", Vector3(3, 0, 3), Vector2(39, 4)],
	["three", &"man.three", Vector3(3, 0, 1), &"farm"],
	["three_across", &"man.three", Vector3(3, 0, 1), Vector2(-50, 0)],
	["three_away", &"man.three", Vector3(3, 0, 1), Vector2(-141, 0)],
	["five", &"man.five", Vector3(2, 0, 2), &"farm"],
	["ledge", &"man.ledge", Vector3(-2, 0, 0), &"farm"],
	["ledge_sun", &"man.ledge", Vector3(-2, 0, 0), Vector2(39, 3)],
	["ledge_away", &"man.ledge", Vector3(-2, 0, 0), Vector2(-141, 0)],
	["yard_sun", &"farm", Vector3(-3, 0, 6), &"coat"],
	["yard_away", &"farm", Vector3(-16, 0, -12), &"barn"],
	["yard_house", &"farm", Vector3(-15.5, 0, -0.5), Vector2(-75, 0)],
	["kitchen", &"farm", Vector3(9.4, 0.12, -5.6), &"hooks"],
]
const COLOURS: Dictionary[StringName, Color] = {
	&"stone": Color(0.52, 0.5, 0.47), &"wood": Color(0.42, 0.34, 0.26),
	&"tile": Color(0.42, 0.25, 0.19), &"tin": Color(0.45, 0.5, 0.54),
}

var _options: Dictionary[String, String] = {}
var _switcher: LookSwitcher

@onready var _camera: Camera3D = $Camera


func _enter_tree() -> void:
	var land: SiteLayout = preload("res://src/world/sites/story_sites.tres")
	GameState.enter_world(GameState.WorldKind.STORY, land.world_seed)


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		_options[argument.get_slice("=", 0).trim_prefix("--")] = argument.substr(argument.find("=") + 1)
	_switcher = find_child("LookSwitcher", true, false)
	if _options.has("boxes"):
		_draw_boxes()
	Engine.max_physics_steps_per_frame = 1
	if _options.has("draft"):
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	_camera.fov = VIEW_DEGREES
	_camera.make_current()
	for view: Array in VIEWS:
		if _options.has("only") and not _options["only"].split(",").has(view[0]):
			continue
		await _go(view)
		for light: String in _options.get("try", "as_is").split("|"):
			_wear(light)
			for frame: int in WARM_FRAMES + (PROBE_FRAMES if view[0] == "kitchen" else 0):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path: String = "%s/%s_%s.png" % [_options["pictures"], light.get_slice(":", 0), view[0]]
			get_viewport().get_texture().get_image().save_png(path)
			print("dusk_looks: ", path)
	get_tree().quit()


func _go(view: Array) -> void:
	RenderingServer.render_loop_enabled = false
	var from: Vector3 = PLACES.at[view[1]] + view[2]
	from.y = ChunkManager.active.ground_height(from) + EYE + (view[2] as Vector3).y
	var to: Vector3
	if view[3] is Vector2:
		var way: Vector2 = view[3]
		var turn: Basis = Basis.from_euler(Vector3(deg_to_rad(way.y), deg_to_rad(way.x), 0.0))
		to = from + turn * Vector3.FORWARD * FAR
	else:
		to = PLACES.at[view[3]] + Vector3.UP
	_camera.look_at_from_position(from, to)
	ChunkManager.active.is_covered = true
	var latest: float = NetManager.local_time() + LONGEST_WAIT
	await get_tree().process_frame
	await get_tree().process_frame
	while not TerrainView.active.is_ready_round(from) and NetManager.local_time() < latest:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true


func _wear(light: String) -> void:
	if light == TODAY:
		_switcher.wear(null)
		return
	var changes: Dictionary[String, String] = {}
	for change: String in light.substr(light.length() if not ":" in light else light.find(":") + 1).split(";", false):
		changes[change.get_slice("=", 0)] = change.get_slice("=", 1)
	var look: Look = (load(changes["from"]) if changes.has("from") else LOOK).duplicate()
	changes.erase("from")
	var sun: Node = get_tree().get_first_node_in_group(LookSwitcher.SUN_GROUP)
	for change: String in changes:
		if change.begins_with(SUN):
			sun.set(change.trim_prefix(SUN), str_to_var(changes[change]))
		else:
			look.set(change, str_to_var(changes[change]))
	_switcher.wear(look)


func _draw_boxes() -> void:
	var solids: Node3D = SOLIDS.instantiate()
	find_child("ColdAcre", true, false).add_child(solids)
	for holder: Node in solids.find_children("*", "CollisionShape3D", true, false):
		var box: BoxShape3D = (holder as CollisionShape3D).shape as BoxShape3D
		if box == null:
			continue
		var paint: StandardMaterial3D = StandardMaterial3D.new()
		paint.albedo_color = COLOURS[SurfaceMaterial.of(holder.get_parent()).id]
		paint.roughness = 0.85
		var mesh: BoxMesh = BoxMesh.new()
		mesh.size = box.size
		mesh.material = paint
		var figure: MeshInstance3D = MeshInstance3D.new()
		figure.mesh = mesh
		holder.add_child(figure)
