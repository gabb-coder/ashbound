class_name Air
extends Node
## Looks now and then what the wind moves near the eye, and lets that move;
## all else stands still and costs nothing. Does nothing where nothing is
## drawn (headless).

const HEADLESS: String = "headless"

@export var settings: AirSettings = preload("res://src/world/scenery/air/default_air.tres")
@export var in_browser: bool = OS.has_feature("web")

var _next_look: float = 0.0


func _ready() -> void:
	set_process(DisplayServer.get_name() != HEADLESS)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye: Vector3 = WorldOrigin.to_world(camera.global_position)
	BentPlants.show_gusts(Vector2(eye.x, eye.z), NetManager.session_time(), settings.gusts)
	_next_look -= delta
	if _next_look <= 0.0:
		_next_look = settings.look_every
		look_from(camera.global_position)


## Has what is near `eye` (in the scene) move, and nothing else.
func look_from(eye: Vector3) -> void:
	var reach: float = settings.reach(in_browser)
	for place: AirMovers in get_tree().get_nodes_in_group(AirMovers.GROUP):
		place.set_process(place.movers().any(func(mover: AirMover) -> bool:
			return mover.global_position.distance_to(eye) <= reach))
