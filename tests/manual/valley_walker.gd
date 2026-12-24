extends RefCounted
## For valley_walk.gd: walks this peer's player from place to place through
## the keys and the mouse, straight at the next place as someone does who
## has only it in sight. Notes how it went. All places are canonical, x and
## z, m.

const KEYS: Array[StringName] = [&"move_forward", &"sprint", &"jump"]
## It is at a place this near, m.
const THERE: float = 1.5
const FASTEST_TURN: float = 0.12
const FACING: float = 0.5
## Less way made than this in so many seconds, and it is stuck, m and s.
const LEAST_WAY: float = 0.8
const LOOK_BACK: float = 2.0
## Stuck this long at one place, it is put down at the next, s.
const GIVES_UP: float = 12.0

var sprints: bool = false
var time: float = 0.0
var walked: float = 0.0
var stuck_seconds: float = 0.0
var steepest: float = 0.0
var slid_seconds: float = 0.0
var slowest: float = INF
## Where it was stuck, and where it had to be put down further on.
var stuck_at: PackedVector2Array = []
var gave_up_at: PackedVector2Array = []

var _player: Player
var _before: Vector2 = Vector2.INF
var _looked_back_at: float = 0.0
var _was: Vector2 = Vector2.INF
var _stuck_since: float = INF
var _turned_on_frame: int = -1


func take(player: Player) -> void:
	_player = player


func at() -> Vector2:
	var place: Vector3 = _player.get_world_position()
	return Vector2(place.x, place.z)


func forget_leg() -> void:
	time = 0.0
	walked = 0.0
	stuck_seconds = 0.0
	steepest = 0.0
	slid_seconds = 0.0
	slowest = INF


## One tick of `delta` s on the way to `place`. True once it is there.
func step_to(place: Vector2, delta: float) -> bool:
	var here: Vector2 = at()
	time += delta
	if _before.is_finite():
		walked += minf(here.distance_to(_before), 1.0)
	_before = here
	if here.distance_to(place) <= THERE:
		_stuck_since = INF
		return true
	var way: Vector2 = here.direction_to(place)
	var off: float = wrapf(_player.get_yaw() - atan2(-way.x, -way.y), -PI, PI)
	_turn(off)
	_press(&"move_forward", absf(off) < FACING)
	_press(&"sprint", sprints and absf(off) < FACING)
	if absf(off) >= FACING:
		# Turning on the spot is not being stuck.
		_was = Vector2.INF
		_looked_back_at = 0.0
	_note(here, delta)
	return _has_given_up(place)


func let_go() -> void:
	for key: StringName in KEYS:
		Input.action_release(key)


func _note(here: Vector2, delta: float) -> void:
	var ground: ChunkManager = ChunkManager.active
	var normal: Vector3 = ground.ground_normal(_player.get_world_position())
	steepest = maxf(steepest, rad_to_deg(acos(clampf(normal.y, -1.0, 1.0))))
	if _player.get_movement_state().stance == PlayerStance.Kind.SLIDE:
		slid_seconds += delta
	_looked_back_at += delta
	if _looked_back_at < LOOK_BACK:
		return
	if _was.is_finite():
		slowest = minf(slowest, here.distance_to(_was) / _looked_back_at)
	var is_stuck: bool = _was.is_finite() and here.distance_to(_was) < LEAST_WAY
	if is_stuck:
		stuck_seconds += _looked_back_at
		if _stuck_since == INF:
			_stuck_since = time
			stuck_at.append(here)
	else:
		_stuck_since = INF
	# As anyone would: a hop at what is in the way.
	_press(&"jump", is_stuck)
	_was = here
	_looked_back_at = 0.0


func _has_given_up(place: Vector2) -> bool:
	if _stuck_since == INF or time - _stuck_since < GIVES_UP:
		return false
	gave_up_at.append(at())
	_stuck_since = INF
	_was = Vector2.INF
	_player.place(on_ground(place))
	return true


## The player's mouse is read once a frame, however many ticks it has.
func _turn(off: float) -> void:
	if _turned_on_frame == Engine.get_process_frames():
		return
	_turned_on_frame = Engine.get_process_frames()
	var turn: float = clampf(off, -FASTEST_TURN, FASTEST_TURN)
	var input: PlayerInput = _player.get_node(^"PlayerInput")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.screen_relative = Vector2(turn, 0.0) / input.mouse_sensitivity
	motion.relative = motion.screen_relative
	Input.parse_input_event(motion)


static func on_ground(place: Vector2, above: float = 0.15) -> Vector3:
	var ground: float = ChunkManager.active.generator.ground_height(place.x, place.y)
	return Vector3(place.x, ground + above, place.y)


static func _press(key: StringName, down: bool) -> void:
	if down and not Input.is_action_pressed(key):
		Input.action_press(key)
	elif not down and Input.is_action_pressed(key):
		Input.action_release(key)
