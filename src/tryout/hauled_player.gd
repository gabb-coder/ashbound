class_name HauledPlayer
extends Node
## Takes the player's body over while a fetcher has it: down onto their back,
## along behind it, and up again. The player's own movement is switched off
## meanwhile, and this places the body: being hauled is, with spawns and
## climbing, a move that is not the player's to make. Turning the head stays
## theirs throughout, on the frame it happens; the body turning under them
## turns the view with it.
##
## Runs after the player and the fetcher, both in a tick and in a frame.

## The back has hit the ground.
signal landed

enum Mode { FREE, FALLING, HELD, LYING, RISING }

const AFTER_THE_OTHERS: int = 20
## The eyes are this far beyond the shoulders when lying, m.
const EYES_BEYOND: float = 0.1

var settings: HaulSettings
var mode: Mode = Mode.FREE
var body: DraggedBody
## How high the shoulders are heading, m.
var height_wanted: float = 0.0
## How fast the body is going, m/s, for what is seen of the speed.
var speed: float = 0.0

var _player: Player
var _head: CameraRig
var _weapon: Weapon
var _height: float = 0.0
var _mode_seconds: float = 0.0
var _rises_from: float = 0.0
## Where the pitch stood as it began, radians, and what has been added since.
var _pitch_before: float = 0.0
var _pitch_given: float = 0.0
## The swing of the head with the fetcher's steps: x aside, y up, m, z roll,
## radians.
var _sway: Vector3 = Vector3.ZERO
var _lump: DampedSpring = DampedSpring.new(16.0)
## The body at the last two ticks: [shoulders, hips, feet, facing, roll].
var _before: Array = []
var _after: Array = []
var _drawn_facing: float = 0.0


func _init(player: Player, haul_settings: HaulSettings) -> void:
	name = &"HauledPlayer"
	_player = player
	settings = haul_settings
	process_priority = AFTER_THE_OTHERS
	process_physics_priority = AFTER_THE_OTHERS


func _ready() -> void:
	_head = _player.get_node(^"Head") as CameraRig
	_weapon = _player.get_node(^"Head/Camera3D/Weapon") as Weapon


func is_free() -> bool:
	return mode == Mode.FREE


## The jaws have closed: from here on the body is not the player's.
func begin(jolt_from: Vector3) -> void:
	body = DraggedBody.new(
		_player.global_position, _player.global_rotation.y, settings.standing_height,
		settings.body_length, settings.back_length
	)
	_height = settings.standing_height
	height_wanted = settings.held_height
	_pitch_before = _player.get_pitch()
	_pitch_given = 0.0
	_drawn_facing = body.facing
	_before = _snapshot()
	_after = _before
	_player.set_physics_process(false)
	var toward: Vector3 = _head.global_basis.inverse() * (jolt_from - _head.global_position)
	_head.add_hurt(1.0, toward)
	_head.add_shake(settings.grip_shake)
	_enter(Mode.FALLING)


## The shoulders are hauled to `to` this tick, the head swinging by `sway`.
func pull(to: Vector3, sway: Vector3) -> void:
	_sway = sway * _head.settings.camera_motion
	body.pull(to, _height)


## A lump in the ground goes by under the back, `strength` 0 to 1.
func bump(strength: float) -> void:
	_lump.push(strength * settings.lump_height * _lump.frequency * exp(1.0))
	_head.add_shake(strength * settings.lump_shake)


## Laid down and left there, `height` up.
func lay_down(height: float) -> void:
	height_wanted = height
	speed = 0.0
	_sway = Vector3.ZERO
	_enter(Mode.LYING)


func rise() -> void:
	if mode == Mode.LYING or mode == Mode.HELD or mode == Mode.FALLING:
		_rises_from = _height
		speed = 0.0
		_sway = Vector3.ZERO
		_enter(Mode.RISING)


## How far through the fall it is, 0 to 1.
func fallen() -> float:
	if mode == Mode.FALLING:
		return clampf(_mode_seconds / settings.fall_seconds, 0.0, 1.0)
	return 0.0 if mode == Mode.FREE else 1.0


## Where the body is drawn now: [shoulders, hips, feet, facing, roll].
func drawn() -> Array:
	var share: float = Engine.get_physics_interpolation_fraction()
	return [
		(_before[0] as Vector3).lerp(_after[0] as Vector3, share),
		(_before[1] as Vector3).lerp(_after[1] as Vector3, share),
		(_before[2] as Vector3).lerp(_after[2] as Vector3, share),
		lerp_angle(_before[3] as float, _after[3] as float, share),
		lerpf(_before[4] as float, _after[4] as float, share),
	]


func _physics_process(delta: float) -> void:
	if mode == Mode.FREE:
		return
	_mode_seconds += delta
	_step_height(delta)
	body.pull(body.shoulders, _height)
	var state: MovementState = _player.get_movement_state()
	state.velocity = Vector3.ZERO
	state.landing_speed = 0.0
	state.previous_aim_amount = 0.0
	state.aim_amount = 0.0
	state.hold_stride()
	state.sprint_share = clampf(speed / settings.run_speed, 0.0, 1.0)
	_weapon.update_handling(false, true, 0.0, delta)
	EventBus.local_view_changed.emit(0.0, _weapon.get_lowered_amount())
	_place(delta)
	_before = _after
	_after = _snapshot()
	if mode == Mode.RISING and _mode_seconds >= settings.rise_seconds:
		_hand_back()


func _step_height(delta: float) -> void:
	match mode:
		Mode.FALLING:
			# As a fall goes: slow to start, and hard at the end.
			var share: float = fallen()
			_height = lerpf(settings.standing_height, settings.held_height, share * share)
			if share >= 1.0:
				_head.add_shake(1.0)
				_enter(Mode.HELD)
				landed.emit()
		Mode.RISING:
			var up: float = smoothstep(0.0, 1.0, _mode_seconds / settings.rise_seconds)
			_height = lerpf(_rises_from, settings.standing_height, up)
		_:
			_height = lerpf(_height, height_wanted, 1.0 - exp(-settings.height_rate * delta))


## Puts the player where the eyes are above, and the eyes over the shoulders.
func _place(delta: float) -> void:
	var down: float = clampf(
		inverse_lerp(settings.standing_height, settings.held_height, _height), 0.0, 1.0
	)
	var along: Vector3 = body.along()
	var aside: Vector3 = along.cross(Vector3.UP)
	var at: Vector3 = body.shoulders - along * EYES_BEYOND * down + aside * _sway.x
	at.y = body.feet.y
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	GameState.set_player_position(_player.get_multiplayer_authority(), _player.get_world_position())
	var above: float = lerpf(settings.eye_above_standing, settings.eye_above_lying, down)
	var bumped: float = _lump.step(delta) * _head.settings.camera_motion
	_head.physics_update(at, _height + above + bumped + _sway.y, delta)


## The view turns with the body under it. What the player adds with the
## mouse has gone in already, whole.
func _process(_delta: float) -> void:
	if mode == Mode.FREE:
		return
	var now: Array = drawn()
	var facing: float = now[3]
	_player.rotate_y(angle_difference(_drawn_facing, facing))
	_drawn_facing = facing
	# On its sling, out of the way, until you are up again.
	_weapon.visible = mode == Mode.FALLING or mode == Mode.RISING
	var aside: float = angle_difference(facing, _player.global_rotation.y)
	var most: float = deg_to_rad(settings.most_look_aside)
	if mode != Mode.RISING and absf(aside) > most:
		_player.rotate_y(clampf(aside, -most, most) - aside)
	var given: float = _pitch_to_give()
	var pitch: float = _player.get_pitch() + given - _pitch_given
	_pitch_given = given
	var up_most: float = deg_to_rad(_player.max_pitch_degrees)
	var down_most: float = up_most if mode == Mode.RISING else deg_to_rad(settings.most_look_down)
	_head.rotation.x = clampf(pitch, -down_most, up_most)
	_head.rotation.z = now[4]


## How far the fall has tipped the head from where it was, radians: thrown
## back, then settling to look along the legs.
func _pitch_to_give() -> float:
	var tick: float = 1.0 / Engine.physics_ticks_per_second
	var since: float = _mode_seconds + Engine.get_physics_interpolation_fraction() * tick
	var thrown: float = deg_to_rad(settings.fall_pitch) * _head.settings.camera_motion
	var settle: float = deg_to_rad(settings.lying_pitch) - _pitch_before
	if mode == Mode.FALLING:
		return thrown * smoothstep(0.0, settings.fall_seconds, since)
	if mode == Mode.HELD:
		var eased: float = smoothstep(0.0, settings.fall_seconds * 2.0, since)
		return lerpf(thrown, settle, eased)
	return _pitch_given


func _snapshot() -> Array:
	return [body.shoulders, body.hips(0.13), body.feet, body.facing, _sway.z]


func _enter(new_mode: Mode) -> void:
	mode = new_mode
	_mode_seconds = 0.0


func _hand_back() -> void:
	mode = Mode.FREE
	_head.rotation.z = 0.0
	_weapon.visible = true
	_player.place(_player.get_world_position())
	_player.set_physics_process(true)
