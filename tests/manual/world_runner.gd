extends RefCounted
## For world_smoke.gd: works this peer's player through the keys, as a person
## would, on a straight run from one place. All places are canonical x and z.

const KEYS: Array[StringName] = [&"move_forward", &"sprint", &"fire"]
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


## Turns along the run, and `up` radians above the horizon.
func face(up: float = 0.0) -> void:
	var player: Player = _spawner.get_local_player()
	var yaw: float = atan2(-_way.x, -_way.y)
	player.apply_look(Vector2(player.get_yaw() - yaw, player.get_pitch() - up))


func hold(keys: Array[StringName]) -> void:
	for key: StringName in keys:
		Input.action_press(key)


func let_go() -> void:
	for key: StringName in KEYS:
		Input.action_release(key)
