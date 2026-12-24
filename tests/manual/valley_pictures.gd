extends Node
## For valley_walk.gd: puts the player down at one place after another on the
## way and keeps a picture of what is to be seen from it, in the real scene.
## Those that are in the folder already it leaves.

signal finished

const Way: GDScript = preload("res://tests/manual/valley_way.gd")
const Walker: GDScript = preload("res://tests/manual/valley_walker.gd")
## Frames before a picture: particles and exposure settle in them.
const WARM_FRAMES: int = 3
const LONGEST_WAIT: float = 60.0

var _main: Node
var _folder: String


func _init(main: Node, folder: String) -> void:
	_main = main
	_folder = folder


func _ready() -> void:
	(_main.get_node(^"HUD") as CanvasLayer).visible = false
	for leg: String in Way.LINES:
		if leg == "down":
			continue
		var line: PackedVector2Array = Way.LINES[leg]
		for index: int in line.size() - 1:
			# From beside each man, as one comes away from him.
			var from: Vector2 = line[index].move_toward(line[index + 1], 3.0)
			await _take("%s_%02d" % [leg, index], from, line[index + 1])
	for view: Array in Way.VIEWS:
		await _take(view[0], view[1], view[2])
	finished.emit()


func _take(title: String, from: Vector2, towards: Vector2) -> void:
	var path: String = "%s/%s.jpg" % [_folder, title]
	if FileAccess.file_exists(path):
		return
	var player: Player = (_main.get_node(^"Players") as PlayerSpawner).get_local_player()
	# Without a graphics card a frame takes longest to draw, so only those of
	# a picture are.
	RenderingServer.render_loop_enabled = false
	player.place(Walker.on_ground(from))
	var veil: GroundVeil = _main.get_node(^"GroundVeil")
	var waited: float = NetManager.local_time() + LONGEST_WAIT
	await get_tree().process_frame
	await get_tree().process_frame
	while veil.is_down() and NetManager.local_time() < waited:
		await get_tree().process_frame
	var way: Vector3 = Walker.on_ground(towards, 1.2) - Walker.on_ground(from, 1.62)
	var yaw: float = atan2(-way.x, -way.z)
	var pitch: float = clampf(atan2(way.y, Vector2(way.x, way.z).length()), -0.35, 0.35)
	player.apply_look(Vector2(player.get_yaw() - yaw, player.get_pitch() - pitch))
	await get_tree().create_timer(veil.lift_seconds + 0.2).timeout
	RenderingServer.render_loop_enabled = true
	for frame: int in WARM_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(path, 0.9)
	print("SMOKE picture=%s from=%.0f,%.0f" % [title, from.x, from.y])
