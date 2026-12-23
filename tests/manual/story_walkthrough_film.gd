extends Node
## For story_walkthrough.gd and story_smoke.gd: keeps a picture of what the
## player sees every few seconds. Only those frames are drawn, so that the
## game keeps its own pace on a machine without a graphics card.

## Frames drawn for each picture: particles and exposure settle in them.
const WARM_FRAMES: int = 3

var _folder: String
var _every: float
var _next: float = 0.0
var _warmed: int = 0
var _number: int = 0


func _init(folder: String, every: float) -> void:
	_folder = folder
	_every = every
	name = &"Film"


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	RenderingServer.frame_post_draw.connect(_keep)


func _process(_delta: float) -> void:
	if not RenderingServer.render_loop_enabled and NetManager.local_time() >= _next:
		_warmed = 0
		RenderingServer.render_loop_enabled = true


func _keep() -> void:
	_warmed += 1
	if _warmed < WARM_FRAMES:
		return
	RenderingServer.render_loop_enabled = false
	_next = NetManager.local_time() + _every
	var picture: Image = get_viewport().get_texture().get_image()
	picture.save_jpg("%s/still_%04d_%03.0fs_%s.jpg" % [
		_folder, _number, NetManager.local_time(), Story.state.flag(&"step")], 0.92)
	_number += 1
