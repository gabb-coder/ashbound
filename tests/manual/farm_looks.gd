extends Node
## Pictures of Cold Acre in the real main scene, Chapter 2 on: from above,
## from the Standing Men, from the ledge and from inside. Needs a display:
##
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --resolution 960x540 \
##     --rendering-method gl_compatibility res://tests/manual/farm_looks.tscn \
##     -- --pictures=/tmp/pictures [--boxes] [--only=man_three,kitchen]
##
## --boxes also draws cold_acre_solids.tscn as plain boxes, coloured by what
## they are made of, and pegs where the animals stand. --hud leaves what is
## written over the view.

const SOLIDS: PackedScene = preload("res://src/world/story/cold_acre_solids.tscn")
const PLACES: ChapterPlaces = preload("res://src/story/content/ch2/places.tres")
const EYE: float = 1.62
const WARM_FRAMES: int = 4
const LONGEST_WAIT: float = 60.0
## So long after somebody is put elsewhere the veil has come down, s.
const VEIL_SECONDS: float = 0.5
## The cards the chapter begins with are over by then, s.
const CARDS_SECONDS: float = 25.0
## Name, from and to (farm frame, m); degrees of view, 0 for the player's own.
const VIEWS: Array[Array] = [
	["above", Vector3(4, 78, 34), Vector3(-2, 0, 4), 45.0],
	["over_house", Vector3(34, 17, 12), Vector3(6, 0, -7), 50.0],
	["yard", Vector3(-15.5, EYE, -0.5), Vector3(9, 1.0, -9), 0.0],
	["house_door", Vector3(10.5, EYE, -18), Vector3(10.5, 1.2, -11), 0.0],
	["kitchen", Vector3(9.4, EYE + 0.12, -5.6), Vector3(16, 1.3, -8.2), 0.0],
	["west_door", Vector3(2.5, EYE, -8.5), Vector3(8.5, 1.6, -6.0), 0.0],
	["byre", Vector3(-1, EYE, -7), Vector3(-5, 1.1, -15), 0.0],
	["stalls", Vector3(1.5, EYE, -16.2), Vector3(-7.5, 0.7, -18.4), 0.0],
	["door_leaf", Vector3(11.5, EYE + 0.12, -8.6), Vector3(9.0, 1.1, -10.8), 0.0],
	["from_the_door", Vector3(8.9, EYE + 0.12, -6.0), Vector3(-10, 0.4, -6.0), 0.0],
	["gate", Vector3(-4, EYE, 14), Vector3(-4, 1.0, 0), 0.0],
	["hooks", Vector3(13.2, EYE, -7.0), Vector3(16, 1.15, -7.9), 0.0],
	["hearth", Vector3(13.6, EYE, -10.4), Vector3(12.0, 0.95, -5.0), 0.0],
	["coat", Vector3(-10.6, EYE, -4.8), Vector3(-12.1, 0.0, -6.1), 60.0],
	["marks", Vector3(7, EYE, 11), Vector3(9.5, 0.0, 15.5), 65.0],
	["note", Vector3(21.06, 1.5, 27.06), Vector3(21.76, 1.27, 27.76), 0.0],
	["note_2", Vector3(20.0, 1.5, 26.0), Vector3(21.76, 1.27, 27.76), 0.0],
	["note_5", Vector3(18.2, 1.5, 24.2), Vector3(21.76, 1.27, 27.76), 0.0],
	["supply", Vector3(76.2, 6.3, -5.2), Vector3(79.2, 5.0, -8.6), 0.0],
	["supply_back", Vector3(80.2, 6.6, -12.4), Vector3(78.6, 4.9, -8.6), 0.0],
	["barn", Vector3(14, EYE, 20), Vector3(-2, 2.5, 28), 0.0],
]
## Views from a place of the chapter towards the farm, and how much closer
## than the player sees them (degrees of view).
const FROM_MEN: Array[Array] = [
	["man_three", &"man.three", 0.0], ["man_three_close", &"man.three", 14.0],
	["man_five", &"man.five", 0.0], ["ledge", &"man.ledge", 0.0],
]
const SPOTS: Array[Vector2] = [Vector2(-15.5, -12.5), Vector2(-3, -12), Vector2(-11.5, 7.5)]
const COLOURS: Dictionary[StringName, Color] = {
	&"stone": Color(0.4, 0.39, 0.37), &"wood": Color(0.36, 0.26, 0.17),
	&"tile": Color(0.38, 0.2, 0.15), &"tin": Color(0.45, 0.5, 0.54),
}

var _options: Dictionary[String, String] = {}
var _camera: Camera3D = Camera3D.new()

@onready var _main: Node = $Main


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		_options[argument.get_slice("=", 0).trim_prefix("--")] = argument.get_slice("=", 1)
	await get_tree().create_timer(1.0).timeout
	Story.start_story(&"ch2")
	await EventBus.story_loaded
	await get_tree().create_timer(1.0).timeout
	_main = get_tree().get_first_node_in_group(StoryLauncher.MAIN_GROUP)
	for layer: Node in _main.find_children("*", "CanvasLayer", true, false):
		if not layer is GroundVeil and not _options.has("hud"):
			(layer as CanvasLayer).visible = false
	if _options.has("hud"):
		RenderingServer.render_loop_enabled = false
		await get_tree().create_timer(CARDS_SECONDS).timeout
	_camera.far = 4000.0
	add_child(_camera)
	if _options.has("boxes"):
		_draw_boxes()
	var farm: Vector3 = PLACES.at[&"farm"]
	for view: Array in FROM_MEN:
		var from: Vector3 = PLACES.at[view[1]] + Vector3.UP * EYE
		# From beside him, not from inside him.
		from += (farm - from).normalized() * 1.5
		await _take(view[0], from, farm + Vector3.UP * 2.0, view[2])
	for view: Array in VIEWS:
		await _take(view[0], farm + view[1], farm + view[2], view[3])
	get_tree().quit()


## A camera of its own looks from `from` to `to` (canonical). The player stands
## under it, unseen: the ground goes by both.
func _take(title: String, from: Vector3, to: Vector3, view: float) -> void:
	if _options.has("only") and not _options["only"].split(",").has(title):
		return
	var player: Player = (_main.get_node(^"Players") as PlayerSpawner).get_local_player()
	RenderingServer.render_loop_enabled = false
	var veil: GroundVeil = _main.get_node(^"GroundVeil")
	var spot: Vector3 = Vector3(from.x, ChunkManager.active.ground_height(from) + 0.2, from.z)
	if player.get_world_position().distance_to(spot) > 1.0:
		player.place(spot)
		await get_tree().create_timer(VEIL_SECONDS).timeout
	# The drawn ground goes by the camera, and the veil waits for it.
	_camera.look_at_from_position(WorldOrigin.to_local(from), WorldOrigin.to_local(to))
	_camera.make_current()
	var latest: float = NetManager.local_time() + LONGEST_WAIT
	while (veil.get_node(^"Cover") as CanvasItem).visible and NetManager.local_time() < latest:
		await get_tree().process_frame
	var eyes: Camera3D = player.find_children("*", "Camera3D", true, false)[0]
	_camera.fov = view if view > 0.0 else eyes.fov
	_camera.look_at_from_position(WorldOrigin.to_local(from), WorldOrigin.to_local(to))
	player.visible = false
	RenderingServer.render_loop_enabled = true
	for frame: int in WARM_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path: String = "%s/%s.jpg" % [_options["pictures"], title]
	get_viewport().get_texture().get_image().save_jpg(path, 0.9)
	print("farm_looks: %s, veil %.2f" % [path, (veil.get_node(^"Cover") as ColorRect).color.a])


func _draw_boxes() -> void:
	var solids: Node3D = SOLIDS.instantiate()
	_main.find_child("ColdAcre", true, false).add_child(solids)
	for holder: Node in solids.find_children("*", "CollisionShape3D", true, false):
		var shape: Shape3D = (holder as CollisionShape3D).shape
		var mesh: PrimitiveMesh
		if shape is BoxShape3D:
			mesh = BoxMesh.new()
			(mesh as BoxMesh).size = (shape as BoxShape3D).size
		else:
			mesh = CylinderMesh.new()
			(mesh as CylinderMesh).height = (shape as CylinderShape3D).height
			(mesh as CylinderMesh).top_radius = (shape as CylinderShape3D).radius
			(mesh as CylinderMesh).bottom_radius = (shape as CylinderShape3D).radius
		_draw(holder, mesh, COLOURS[SurfaceMaterial.of(holder.get_parent()).id])
	for spot: Vector2 in SPOTS:
		var peg: BoxMesh = BoxMesh.new()
		peg.size = Vector3(0.4, 1.0, 1.4)
		_draw(solids, peg, Color(0.12, 0.1, 0.1), Vector3(spot.x, 0.5, spot.y))


func _draw(parent: Node, mesh: PrimitiveMesh, colour: Color, at: Vector3 = Vector3.ZERO) -> void:
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = colour
	paint.roughness = 0.85
	mesh.material = paint
	var figure: MeshInstance3D = MeshInstance3D.new()
	figure.mesh = mesh
	figure.position = at
	parent.add_child(figure)
