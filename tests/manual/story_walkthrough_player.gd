extends RefCounted
## For story_walkthrough.gd and story_smoke.gd: works this peer's player as a
## person at the desk would, through the keys and the mouse PlayerInput reads.
## Nothing here moves, turns or arms it directly, or asks the story for
## anything. All points are canonical.

const KEYS: Array[StringName] = [
	&"move_forward", &"sprint", &"crouch", &"fire", &"aim", &"reload",
	&"interact",
]
## The furthest it turns in a frame, radians.
const FASTEST_TURN: float = 0.12
## It walks once it faces its way within this, radians.
const FACING: float = 0.5
const REPATH_SECONDS: float = 0.5
## A corner of the way this near is passed, m.
const CORNER_PASSED: float = 0.7
## A round goes off with the sights this near the middle of the target, m.
const AIM_LEEWAY: float = 0.25
## It stops this much inside a thing's reach, m.
const REACH_TO_SPARE: float = 0.4
## A hold that has had no answer is asked for again after this, s.
const ASK_AGAIN_SECONDS: float = 1.0
## E is up this long between two presses, and down this long for a tap, s.
const FINGER_SECONDS: float = 0.1

## The hold it is at, &"" for none.
var holding: StringName = &""
## Knows the ways round what stands in the yard. Left null, the monsters'
## own, which a guest does not have.
var map: NavBaker
## Off: it walks straight at what it is sent to, and whoever sends it knows
## the corners.
var finds_ways: bool = true

var _player: Player
var _path: PackedVector3Array = PackedVector3Array()
var _path_to: Vector3 = Vector3.INF
var _path_at: float = -INF
var _asked_at: float = -INF
var _turned_on_frame: int = -1


## Once a tick, with whichever player is this peer's now.
func take(player: Player) -> void:
	if player != _player:
		_player = player
		holding = &""
		_path_to = Vector3.INF


func get_player() -> Player:
	return _player


func at() -> Vector3:
	return _player.get_world_position()


func eyes() -> Vector3:
	return WorldOrigin.to_world(_player.get_eye_position())


func ammunition() -> int:
	return _weapon().ammo_in_magazine + _weapon().ammo_in_reserve


## Lets every key go, and whatever it held.
func let_go() -> void:
	for key: StringName in KEYS:
		Input.action_release(key)
	stop_holding()


## Walks towards `point`, round what is in the way. True once `near` m or
## less from it, across the ground, and standing still there.
func go_to(point: Vector3, near: float) -> bool:
	if _across(at(), point) <= near:
		_press(&"move_forward", false)
		return true
	stop_holding()
	var next: Vector3 = _next_corner(point)
	look_at_point(Vector3(next.x, eyes().y, next.z))
	var way: Vector3 = next - at()
	var off: float = absf(wrapf(atan2(-way.x, -way.z) - _player.get_yaw(), -PI, PI))
	_press(&"move_forward", off < FACING)
	return false


## Walks until `thing` is within reach of its eyes, as what stands on
## something solid is before one is at it. True once it is.
func go_to_reach(thing: Holdable) -> bool:
	var there: Vector3 = WorldOrigin.to_world(thing.global_position)
	if eyes().distance_to(there) > thing.reach - REACH_TO_SPARE:
		return go_to(there, 0.0)
	_press(&"move_forward", false)
	return true


## Turns towards `point` with the mouse, and returns how far off it still
## is, radians.
func look_at_point(point: Vector3) -> float:
	var way: Vector3 = point - eyes()
	var yaw_off: float = wrapf(_player.get_yaw() - atan2(-way.x, -way.z), -PI, PI)
	var pitch_off: float = _player.get_pitch() - atan2(way.y, Vector2(way.x, way.z).length())
	# The player takes the mouse in once a frame, however many ticks it has.
	if _turned_on_frame != Engine.get_process_frames():
		_turned_on_frame = Engine.get_process_frames()
		var turn: Vector2 = Vector2(yaw_off, pitch_off).limit_length(FASTEST_TURN)
		var input: PlayerInput = _player.get_node(^"PlayerInput")
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.screen_relative = turn / input.mouse_sensitivity
		motion.relative = motion.screen_relative
		Input.parse_input_event(motion)
	return Vector2(yaw_off, pitch_off).length()


## Aims at `point` and fires while on it.
func shoot(point: Vector3) -> void:
	_press(&"move_forward", false)
	_press(&"aim", true)
	var off: float = look_at_point(point)
	var on_it: bool = off * eyes().distance_to(point) < AIM_LEEWAY
	_press(&"fire", on_it and not _weapon().is_reloading())


## Lowers its sights, and tops up a magazine at rest.
func cease_fire() -> void:
	_press(&"fire", false)
	_press(&"aim", false)
	var weapon: Weapon = _weapon()
	var is_short: bool = weapon.ammo_in_magazine < weapon.data.magazine_size / 2
	_press(&"reload", is_short and weapon.ammo_in_reserve > 0 and not weapon.is_reloading())


## Holds `thing` until it is done or stop_holding().
func hold(thing: Holdable) -> void:
	look_at_point(WorldOrigin.to_world(thing.global_position))
	var now: float = NetManager.local_time()
	var is_answered: bool = Story.get_hold(thing.id) != null
	if holding == thing.id and (is_answered or now < _asked_at + ASK_AGAIN_SECONDS):
		_press(&"interact", now >= _asked_at + FINGER_SECONDS)
		return
	stop_holding()
	holding = thing.id
	_asked_at = now


func stop_holding() -> void:
	_press(&"interact", false)
	holding = &""


## Puts down what it carries. To be called every tick until that is done.
func put_down() -> void:
	var is_down: bool = fmod(NetManager.local_time(), 2.0 * FINGER_SECONDS) < FINGER_SECONDS
	_press(&"interact", is_down)


func sprint(is_on: bool) -> void:
	_press(&"sprint", is_on)


func crouch(is_on: bool) -> void:
	_press(&"crouch", is_on)


func _next_corner(point: Vector3) -> Vector3:
	if not finds_ways:
		return point
	var now: float = NetManager.local_time()
	if point != _path_to or now >= _path_at + REPATH_SECONDS:
		_path_to = point
		_path_at = now
		# Without the first of it, which is where it stands.
		var known: NavBaker = map if map != null else Combat.enemies.get_container().baker
		_path = known.find_path(at(), point).slice(1)
	while not _path.is_empty() and _across(at(), _path[0]) <= CORNER_PASSED:
		_path.remove_at(0)
	return _path[0] if not _path.is_empty() else point


func _weapon() -> Weapon:
	return _player.get_node(^"Head/Camera3D/Weapon")


static func _press(key: StringName, down: bool) -> void:
	if down and not Input.is_action_pressed(key):
		Input.action_press(key)
	elif not down and Input.is_action_pressed(key):
		Input.action_release(key)


static func _across(from: Vector3, to: Vector3) -> float:
	return Vector2(to.x - from.x, to.z - from.z).length()
