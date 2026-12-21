extends GutTest
## The first-person camera and held weapon on the real player scene.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const FLOOR_SIZE: Vector3 = Vector3(200.0, 1.0, 200.0)
const CURB_HEIGHT: float = 0.25
const CURB_FACE_Z: float = -3.0
const SETTLE_FRAMES: int = 10
## Far enough from the origin to make it move.
const ORIGIN_SHIFT_DISTANCE: float = 530.0
const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_right", &"jump", &"sprint", &"aim", &"fire", &"crouch",
]

var _settings: PlayerMovementSettings
var _rig_settings: CameraRigSettings
var _player: Player
var _head: CameraRig
var _camera: Camera3D
var _weapon: Weapon


func before_each() -> void:
	WorldOrigin.reset()
	_settings = load("res://src/player/default_movement_settings.tres")
	_add_box(FLOOR_SIZE, Vector3(0.0, -FLOOR_SIZE.y / 2.0, 0.0))
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_head = _player.get_node("Head")
	_camera = _player.get_node("Head/Camera3D")
	_weapon = _player.get_node("Head/Camera3D/Weapon")
	# Each test gets its own copy, so changing a setting cannot leak.
	_rig_settings = _head.settings.duplicate()
	_head.settings = _rig_settings
	await wait_physics_frames(SETTLE_FRAMES)


func after_each() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)
	WorldOrigin.reset()


func _add_box(size: Vector3, at: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child_autofree(body)


## Largest distance of the camera from the true eye over `frames`.
func _largest_offset(frames: int) -> float:
	var largest: float = 0.0
	for _frame: int in frames:
		await wait_process_frames(1)
		largest = maxf(largest, _head.get_cosmetic_offset().length())
	return largest


func test_camera_rests_on_the_eye_when_standing_still() -> void:
	await wait_process_frames(30)
	assert_almost_eq(_head.global_position, _player.get_eye_position(), Vector3.ONE * 0.001)
	assert_almost_eq(_head.get_cosmetic_offset().length(), 0.0, 0.0005)
	assert_almost_eq(_camera.fov, _rig_settings.base_fov, 0.01)


func test_walking_bobs_the_camera_and_stopping_stills_it() -> void:
	Input.action_press(&"move_forward")
	await wait_physics_frames(60)
	var walking: float = await _largest_offset(40)
	assert_between(walking, 0.004, 0.03, "a visible bob, not a lurch")
	Input.action_release(&"move_forward")
	await wait_physics_frames(60)
	var stopped_at: Vector3 = _head.get_cosmetic_offset()
	await wait_process_frames(20)
	assert_almost_eq(
		_head.get_cosmetic_offset(), stopped_at, Vector3.ONE * 0.0002, "no bob without steps"
	)


func test_camera_motion_setting_removes_every_cosmetic_layer() -> void:
	_rig_settings.camera_motion = 0.0
	Input.action_press(&"move_forward")
	Input.action_press(&"move_right")
	Input.action_press(&"sprint")
	Input.action_press(&"jump")
	_head.add_hurt(1.0, Vector3(-1.0, 0.0, 1.0))
	var largest: float = 0.0
	var widest: float = 0.0
	var most_roll: float = 0.0
	var most_pitch: float = 0.0
	for _frame: int in 150:
		await wait_process_frames(1)
		largest = maxf(largest, _head.get_cosmetic_offset().length())
		widest = maxf(widest, _camera.fov)
		most_roll = maxf(most_roll, absf(_camera.rotation.z))
		most_pitch = maxf(most_pitch, absf(_camera.rotation.x))
	assert_eq(largest, 0.0)
	assert_eq(most_roll, 0.0)
	assert_eq(most_pitch, 0.0, "not even a blow tips it")
	assert_almost_eq(widest, _rig_settings.base_fov, 0.001)


func test_a_jolt_rattles_the_camera_then_it_stills() -> void:
	_head.add_shake(1.0)
	var largest: float = 0.0
	var most_roll: float = 0.0
	for _frame: int in 12:
		await wait_process_frames(1)
		largest = maxf(largest, _head.get_cosmetic_offset().length())
		most_roll = maxf(most_roll, absf(_camera.rotation.z))
		assert_eq(_camera.rotation.x, 0.0, "a shake never tips the view up or down")
		assert_eq(_camera.rotation.y, 0.0, "or turns it")
	assert_gt(largest, 0.002)
	assert_gt(most_roll, deg_to_rad(0.2))
	await wait_seconds(1.0 / _rig_settings.shake_decay + 0.2)
	assert_almost_eq(_head.get_cosmetic_offset().length(), 0.0, 0.0001)
	assert_almost_eq(_camera.rotation.z, 0.0, 0.0001)


func test_camera_motion_setting_removes_the_shake() -> void:
	_rig_settings.camera_motion = 0.0
	_head.add_shake(1.0)
	var largest: float = 0.0
	var most_roll: float = 0.0
	for _frame: int in 12:
		await wait_process_frames(1)
		largest = maxf(largest, _head.get_cosmetic_offset().length())
		most_roll = maxf(most_roll, absf(_camera.rotation.z))
	assert_eq(largest, 0.0)
	assert_eq(most_roll, 0.0)


func test_firing_jolts_the_camera() -> void:
	await wait_seconds(1.0)
	assert_almost_eq(_head.get_cosmetic_offset().length(), 0.0, 0.00001, "still at rest")
	Input.action_press(&"fire")
	var largest: float = await _largest_offset(8)
	Input.action_release(&"fire")
	assert_gt(largest, 0.0005)


func test_a_round_striking_close_by_jolts_the_camera_and_a_far_one_does_not() -> void:
	await wait_seconds(1.0)
	var eye: Vector3 = WorldOrigin.to_world(_head.global_position)
	var far: Vector3 = eye + Vector3.FORWARD * (_rig_settings.impact_shake_range + 1.0)
	EventBus.surface_struck.emit(far, &"stone", 800.0)
	assert_almost_eq(await _largest_offset(6), 0.0, 0.00001)
	EventBus.surface_struck.emit(eye + Vector3.FORWARD * 0.5, &"stone", 800.0)
	assert_gt(await _largest_offset(6), 0.001)


func test_landing_dips_the_camera_then_recovers() -> void:
	Input.action_press(&"jump")
	await wait_physics_frames(3)
	Input.action_release(&"jump")
	var lowest: float = 0.0
	for _frame: int in 120:
		await wait_process_frames(1)
		lowest = minf(lowest, _head.get_cosmetic_offset().y)
	assert_between(lowest, -0.2, -0.02, "a dip you can see, in proportion to a small jump")
	assert_almost_eq(_head.get_cosmetic_offset().y, 0.0, 0.002, "and it settles")


func test_strafing_leans_the_camera_into_the_move() -> void:
	Input.action_press(&"move_right")
	await wait_physics_frames(90)
	assert_lt(_camera.rotation.z, deg_to_rad(-0.5), "rolled to the right")
	assert_gt(_camera.rotation.z, deg_to_rad(-4.0), "but only slightly")


func test_sprint_widens_the_view_and_aiming_narrows_it() -> void:
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await wait_physics_frames(150)
	assert_almost_eq(_camera.fov, _rig_settings.base_fov + _rig_settings.sprint_fov, 0.3)
	Input.action_release(&"sprint")
	Input.action_release(&"move_forward")
	Input.action_press(&"aim")
	await wait_physics_frames(120)
	var wide: float = tan(deg_to_rad(_rig_settings.base_fov) / 2.0)
	var narrow: float = tan(deg_to_rad(_camera.fov) / 2.0)
	assert_almost_eq(wide / narrow, _weapon.data.aim_zoom, 0.01)


func test_a_step_up_is_smoothed_for_the_camera() -> void:
	_add_box(Vector3(4.0, CURB_HEIGHT, 6.0), Vector3(0.0, CURB_HEIGHT / 2.0, CURB_FACE_Z - 3.0))
	Input.action_press(&"move_forward")
	var last_body: float = _player.global_position.y
	var biggest_body_jump: float = 0.0
	var most_behind: float = 0.0
	# How long the eye stays behind the body, counted in the game's own
	# time so that slow frames do not change the answer.
	var catching_up: bool = false
	var catch_up_seconds: float = 0.0
	for _frame: int in 200:
		await wait_process_frames(1)
		biggest_body_jump = maxf(biggest_body_jump, absf(_player.global_position.y - last_body))
		last_body = _player.global_position.y
		var behind: float = _player.get_eye_position().y - _head.global_position.y
		most_behind = maxf(most_behind, behind)
		if behind > CURB_HEIGHT * 0.2:
			catching_up = true
		elif behind < CURB_HEIGHT * 0.1:
			catching_up = false
		if catching_up:
			catch_up_seconds += get_process_delta_time()
		if _player.global_position.z < CURB_FACE_Z - 1.5:
			break
	assert_almost_eq(_player.global_position.y, CURB_HEIGHT, 0.02, "climbed the curb")
	assert_gt(biggest_body_jump, 0.08, "the body pops up it")
	assert_gt(most_behind, 0.08, "the eye trails the body up")
	assert_gt(catch_up_seconds, 3.0 / Engine.physics_ticks_per_second, "over several steps")
	await wait_physics_frames(60)
	var eye_height: float = _head.global_position.y - _player.global_position.y
	assert_almost_eq(eye_height, _settings.stand_eye_height, 0.01, "and catches up")


func test_camera_goes_with_a_teleport_at_once() -> void:
	_player.global_position = Vector3(40.0, 0.0, 40.0)
	await wait_physics_frames(2)
	await wait_process_frames(1)
	assert_almost_eq(_head.global_position, _player.get_eye_position(), Vector3.ONE * 0.01)


func test_camera_follows_the_body_through_an_origin_shift() -> void:
	_player.global_position = Vector3(ORIGIN_SHIFT_DISTANCE, 0.0, 0.0)
	await wait_physics_frames(3)
	await wait_process_frames(1)
	assert_ne(WorldOrigin.offset, Vector3i.ZERO, "the origin moved")
	assert_almost_eq(_head.global_position, _player.get_eye_position(), Vector3.ONE * 0.01)


func test_shots_start_at_the_true_eye_whatever_the_camera_is_doing() -> void:
	watch_signals(_weapon)
	Input.action_press(&"move_forward")
	Input.action_press(&"move_right")
	await wait_physics_frames(45)
	Input.action_press(&"fire")
	await wait_physics_frames(3)
	assert_gt(_head.get_cosmetic_offset().length(), 0.001, "the camera is off the eye")
	assert_signal_emitted(_weapon, "fired")
	var shot: Shot = get_signal_parameters(_weapon, "fired", 0)[0]
	var eye_height: float = WorldOrigin.to_local(shot.origin).y - _player.global_position.y
	assert_almost_eq(eye_height, _settings.stand_eye_height, 0.001)


func test_aiming_brings_the_sight_onto_the_view_axis_and_hides_the_crosshair() -> void:
	watch_signals(EventBus)
	Input.action_press(&"aim")
	await wait_physics_frames(60)
	await wait_process_frames(30)
	var viewmodel: WeaponViewmodel = _weapon.get_node("Viewmodel")
	var sight: Vector3 = _camera.to_local(viewmodel.aim_point.global_position)
	assert_almost_eq(sight.x, 0.0, 0.002, "centred")
	assert_almost_eq(sight.y, 0.0, 0.002, "level with the eye")
	assert_almost_eq(-sight.z, viewmodel.settings.aim_eye_relief, 0.005)
	assert_almost_eq(_weapon.get_aim_amount(), 1.0, 0.001)
	var last: Array = get_signal_parameters(EventBus, "local_view_changed")
	assert_almost_eq(last[0], 1.0, 0.001, "the HUD was told")


func test_aiming_slows_the_walk_and_cancels_a_sprint() -> void:
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await wait_physics_frames(150)
	assert_eq(_player.get_movement_state().stance, PlayerStance.Kind.SPRINT)
	Input.action_press(&"aim")
	await wait_physics_frames(120)
	assert_eq(_player.get_movement_state().stance, PlayerStance.Kind.STAND)
	var aimed_speed: float = _settings.walk_speed * _settings.aim_speed_scale
	assert_almost_eq(_player.velocity.length(), aimed_speed, 0.02)


func test_sprinting_lowers_the_weapon_and_delays_the_first_shot() -> void:
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await wait_physics_frames(90)
	assert_almost_eq(_weapon.get_lowered_amount(), 1.0, 0.001)
	var full: int = _weapon.ammo_in_magazine
	Input.action_press(&"fire")
	await wait_physics_frames(4)
	assert_eq(_weapon.ammo_in_magazine, full, "nothing fires from a lowered weapon")
	assert_ne(_player.get_movement_state().stance, PlayerStance.Kind.SPRINT, "firing ends the sprint")
	await wait_physics_frames(30)
	assert_lt(_weapon.ammo_in_magazine, full, "it fires once the weapon is up")
	assert_eq(_weapon.get_lowered_amount(), 0.0)
