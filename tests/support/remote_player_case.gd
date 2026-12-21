class_name RemotePlayerCase
extends GutTest
## Shared by the tests of another peer's player on the real player scene,
## driven on a clock the test controls: updates are sent at the usual rate
## and the player is drawn a frame at a time, while the test listens for
## footfalls and watches where it is drawn.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const FOLEY_SETTINGS: FoleySettings = preload("res://src/player/default_foley_settings.tres")
const REMOTE_PEER_ID: int = 2
const FRAME: float = 1.0 / 60.0
const SEND_INTERVAL: float = 0.05
const START: float = 100.0
## Far enough to be a respawn, well past the player snap distance.
const RESPAWN_JUMP: Vector3 = Vector3(20.0, 0.0, 0.0)
const NEAR: float = 0.01
const STAND: PlayerStance.Kind = PlayerStance.Kind.STAND
const CROUCH: PlayerStance.Kind = PlayerStance.Kind.CROUCH
const DOWNED: PlayerStance.Kind = PlayerStance.Kind.DOWNED

var _player: Player
var _remote: PlayerRemote
var _settings: PlayerMovementSettings
var _now: float = START
var _next_send: float = START
var _feet: FootstepFoley
## Footfalls and landings heard while driving.
var _footwork: int = 0
## Falls (a downed body meeting the ground) heard while driving.
var _falls: int = 0
## Where a jump in the test goes from and to; drawn positions at neither
## count as `_between`.
var _jump_from: Vector3 = Vector3.ZERO
var _jump_to: Vector3 = RESPAWN_JUMP
var _between: int = 0
## Highest eye and most upright stance drawn while at `_jump_from`, m.
var _highest_eye_at_start: float = 0.0
var _stood_at_start: bool = false


func before_each() -> void:
	WorldOrigin.reset()
	_settings = load("res://src/player/default_movement_settings.tres")
	_player = PLAYER_SCENE.instantiate()
	_player.set_multiplayer_authority(REMOTE_PEER_ID)
	add_child_autofree(_player)
	# The test draws the player itself, on its own clock.
	_player.set_process(false)
	_remote = _player._remote
	_now = START
	_next_send = START
	_feet = FootstepFoley.new(FOLEY_SETTINGS)
	_footwork = 0
	_falls = 0
	_jump_from = Vector3.ZERO
	_jump_to = RESPAWN_JUMP
	_between = 0
	_highest_eye_at_start = 0.0
	_stood_at_start = false


func after_each() -> void:
	WorldOrigin.reset()


## Sends updates at the usual rate and draws a frame at a time, for
## `seconds`, with the player reported at `at` and `stance`, facing `yaw`
## radians.
func _drive(
	seconds: float, at: Vector3, stance: PlayerStance.Kind, aiming: bool = false,
	yaw: float = 0.0
) -> void:
	var flags: int = PlayerStateFlags.pack(stance, true, aiming, false)
	var until: float = _now + seconds
	while _now < until:
		while _next_send <= _now:
			_player.push_remote_state(_next_send, _next_send, at, yaw, 0.0, flags)
			_next_send += SEND_INTERVAL
		if _remote.update(_now, FRAME):
			_listen()
		_now += FRAME


## Clears what has been watched so far.
func _forget_watched() -> void:
	_between = 0
	_footwork = 0
	_highest_eye_at_start = 0.0
	_stood_at_start = false


func _listen() -> void:
	for done: FootstepFoley.Footwork in _feet.update(_remote.movement.state):
		if done.kind == FootstepFoley.Kind.FOOTFALL or done.kind == FootstepFoley.Kind.LANDING:
			_footwork += 1
		elif done.kind == FootstepFoley.Kind.FALL:
			_falls += 1
	var drawn: Vector3 = _player.global_position
	if drawn.distance_to(_jump_from) > NEAR and drawn.distance_to(_jump_to) > NEAR:
		_between += 1
	if drawn.distance_to(_jump_from) <= NEAR:
		var head: Node3D = _player.get_node("Head")
		_highest_eye_at_start = maxf(_highest_eye_at_start, head.position.y)
		_stood_at_start = _stood_at_start or _remote.movement.stance.kind != DOWNED


func _capsule() -> CapsuleShape3D:
	var collider: CollisionShape3D = _player.get_node("CollisionShape3D")
	return collider.shape


func _eye_height() -> float:
	var head: Node3D = _player.get_node("Head")
	return head.position.y
