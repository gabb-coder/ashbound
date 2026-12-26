extends RefCounted
## For world_smoke.gd: works this peer's player through the keys, as a person
## would, on a straight run from one place. All places are canonical x and z.

const WorldSpots: GDScript = preload("res://tests/manual/world_spots.gd")
const KEYS: Array[StringName] = [&"move_forward", &"sprint", &"aim", &"fire"]
## A player this near the start, or the line of the run, is there, m.
const THERE: float = 4.0

var _spawner: PlayerSpawner
var _from: Vector2
var _way: Vector2


func _init(spawner: PlayerSpawner, from: Vector2, way: Vector2) -> void:
	_spawner = spawner
	_from = from
	_way = way


func is_at_start() -> bool:
	return has_run(-THERE) and not has_run(THERE)


## Whether the player is on the run, and at least `distance` m along it.
func has_run(distance: float) -> bool:
	var at: Vector3 = _spawner.get_local_player().get_world_position()
	var from_start: Vector2 = Vector2(at.x, at.z) - _from
	return from_start.dot(_way) >= distance and absf(from_start.cross(_way)) < THERE


## Turns along the run.
func face() -> void:
	face_to(Vector2(atan2(-_way.x, -_way.y), 0.0))


## Turns so far round and up, radians, as Player.get_yaw() and get_pitch() say.
func face_to(aim: Vector2) -> void:
	var player: Player = _spawner.get_local_player()
	player.apply_look(Vector2(player.get_yaw() - aim.x, player.get_pitch() - aim.y))


## Turns the sights on `point` (canonical), as high over it as its distance asks
## for, from wherever the run has ended.
func aim_at(point: Vector3) -> void:
	var eye: Vector3 = WorldOrigin.to_world(_spawner.get_local_player().get_eye_position())
	face_to(WorldSpots.sights_on(point, eye))


func hold(keys: Array[StringName]) -> void:
	for key: StringName in keys:
		Input.action_press(key)


func let_go() -> void:
	for key: StringName in KEYS:
		Input.action_release(key)
