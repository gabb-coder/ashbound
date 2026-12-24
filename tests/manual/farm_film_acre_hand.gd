extends "res://tests/manual/story_walkthrough_player.gd"
## The hands of the player that farm_film_acre.gd films. They turn as smoothly
## as hands do: the film has one tick to a frame, and the mouse is taken in
## after it, so the whole way at once would swing to and fro for good.

const SHARE: float = 0.25

## Whether it walks straight at where it is told to go.
var is_straight: bool = false


func look_at_point(point: Vector3) -> float:
	var way: Vector3 = point - eyes()
	var off: Vector2 = Vector2(
		wrapf(_player.get_yaw() - atan2(-way.x, -way.z), -PI, PI),
		_player.get_pitch() - atan2(way.y, Vector2(way.x, way.z).length()))
	if _turned_on_frame != Engine.get_process_frames():
		_turned_on_frame = Engine.get_process_frames()
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.screen_relative = (off * SHARE).limit_length(FASTEST_TURN) / (
			(_player.get_node(^"PlayerInput") as PlayerInput).mouse_sensitivity)
		motion.relative = motion.screen_relative
		Input.parse_input_event(motion)
	return off.length()


func _next_corner(point: Vector3) -> Vector3:
	return point if is_straight else super(point)
