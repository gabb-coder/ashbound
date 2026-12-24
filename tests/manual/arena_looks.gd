extends Node3D
## Pictures of free roam's arena with nobody in it and nothing that moves by
## chance (no embers, smoke or sparks), so that two builds can be compared
## pixel by pixel. Needs a display:
##
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --resolution 960x540 \
##     --rendering-method gl_compatibility res://tests/manual/arena_looks.tscn \
##     -- --pictures=/tmp/pictures [--only=start,man_3]

const GROUND_SEED: int = 4871
const EYE: float = 1.62
const VIEW_DEGREES: float = 75.0
const WARM_FRAMES: int = 12
const LONGEST_WAIT: float = 90.0
## Name, from and to (canonical, m).
const VIEWS: Array[Array] = [
	["start", Vector3(0.0, EYE, 0.0), Vector3(0.0, 1.4, -24.0)],
	["yard_away", Vector3(-22.0, EYE, -40.0), Vector3(6.0, 1.0, 4.0)],
	["yard_sun", Vector3(20.0, EYE, 14.0), Vector3(-34.0, 6.0, -52.0)],
	["blocks", Vector3(18.0, EYE, -24.0), Vector3(30.0, 6.0, -58.0)],
	["man_3", Vector3(2.0, EYE, -7.76), Vector3(0.0, 1.0, -10.0)],
	["man_10", Vector3(6.0, EYE, -2.0), Vector3(0.0, 1.0, -10.0)],
	["man_30", Vector3(3.0, EYE, 19.8), Vector3(0.0, 1.0, -10.0)],
	["man_side_3", Vector3(-2.4, EYE, -11.8), Vector3(0.0, 1.0, -10.0)],
]

var _options: Dictionary[String, String] = {}

@onready var _camera: Camera3D = $Camera


func _enter_tree() -> void:
	GameState.enter_world(GameState.WorldKind.FREE, GROUND_SEED)


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		_options[argument.get_slice("=", 0).trim_prefix("--")] = argument.get_slice("=", 1)
	for cloud: Node in find_children("*", "GPUParticles3D", true, false):
		(cloud as GPUParticles3D).visible = false
	_camera.fov = VIEW_DEGREES
	_camera.make_current()
	for view: Array in VIEWS:
		if not _options.has("only") or _options["only"].split(",").has(view[0]):
			await _take(view[0], view[1], view[2])
	get_tree().quit()


func _take(title: String, from: Vector3, to: Vector3) -> void:
	RenderingServer.render_loop_enabled = false
	_camera.look_at_from_position(WorldOrigin.to_local(from), WorldOrigin.to_local(to))
	ChunkManager.active.is_covered = true
	var latest: float = NetManager.local_time() + LONGEST_WAIT
	await get_tree().process_frame
	await get_tree().process_frame
	while not TerrainView.active.is_ready_round(from) and NetManager.local_time() < latest:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for frame: int in WARM_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path: String = "%s/%s.png" % [_options["pictures"], title]
	get_viewport().get_texture().get_image().save_png(path)
	print("arena_looks: ", path)
