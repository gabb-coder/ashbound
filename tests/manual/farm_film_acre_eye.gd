extends Node
## The film that farm_film_acre.gd makes: whose eyes it is seen with
## (--eye=NAME) and the stills it is taken in (--stills=FOLDER), one every
## --every=SECONDS from --from=SECONDS on.

const Film := preload("res://tests/manual/farm_film_acre.gd")
## Where the film is taken from and what it looks at (farm frame, m).
const EYES: Dictionary[String, Array] = {
	"yard": [Vector3(4.5, 3.4, 4.5), Vector3(-7, 0.4, -7)],
	"barn": [Vector3(12.5, 2.4, 17.5), Vector3(0, 0.7, 23.5)],
	"east": [Vector3(16.5, 2.4, 20.0), Vector3(5.5, 0.6, 27.5)],
	"water": [Vector3(-23, 2.0, -9.5), Vector3(-30.5, 0.6, -14)],
	"house": [Vector3(12.0, 1.7, -6.2), Vector3(-8, 0.4, -6.5)],
}
## A still is taken from the second of these: the first has the last one's light.
const DRAW_FRAMES: int = 2

var film: Film
var _camera: Camera3D
var _since_still: float = 0.0
var _warmed: int = 0
var _number: int = 0


## The film's own camera, unless it is the player's eyes.
func take() -> void:
	if film.options["eye"] == "player":
		return
	_camera = Camera3D.new()
	_camera.fov = 60.0
	_camera.far = 4000.0
	add_child(_camera)
	for layer: Node in film.main.find_children("*", "CanvasLayer", true, false):
		if not layer is GroundVeil:
			(layer as CanvasLayer).visible = false
	_camera.make_current()


func _aim_eye() -> void:
	if _camera == null:
		return
	_camera.make_current()
	var from: Vector3 = film.MIDDLE + Vector3(0, 6, 8)
	var to: Vector3 = film.MIDDLE
	if EYES.has(film.options["eye"]):
		from = film.MIDDLE + EYES[film.options["eye"]][0]
		to = film.MIDDLE + EYES[film.options["eye"]][1]
	elif not film.here().is_empty():
		var one: Monster = film.here()[0]
		to = one.get_world_position() + Vector3.UP * 0.6
		# From its left, a little ahead of it: head, paws and what it digs at.
		from = to + Vector3(-1.2, 0.7, 3.4).rotated(Vector3.UP, one.motor.facing - PI * 0.5)
	_camera.look_at_from_position(WorldOrigin.to_local(from), WorldOrigin.to_local(to))


func _process(delta: float) -> void:
	if not film.options.has("stills") or film.plays_from == INF:
		return
	_aim_eye()
	if film.seconds - film.plays_from < float(film.options["from"]):
		RenderingServer.render_loop_enabled = false
		return
	_since_still += delta
	var draws: bool = _since_still >= float(film.options["every"])
	RenderingServer.render_loop_enabled = draws
	if not draws:
		return
	_warmed += 1
	if _warmed < DRAW_FRAMES:
		return
	_warmed = 0
	_since_still = 0.0
	var path: String = "%s/still_%04d_%05.1fs.jpg" % [film.options["stills"], _number, film.seconds - film.plays_from]
	_number += 1
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(path, 0.9)
