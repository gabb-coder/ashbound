extends GutTest
## The body other players see: posed from the movement another peer reports.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const SPAWNER_SCRIPT: GDScript = preload("res://src/net/player_spawner.gd")
const TEST_PORT: int = 47785
const OTHER: int = 5
const REPORTED_POSITION: Vector3 = Vector3(6.0, 0.0, -9.0)
const SETTLE_SECONDS: float = 0.4
const STAND: PlayerStance.Kind = PlayerStance.Kind.STAND
const CROUCH: PlayerStance.Kind = PlayerStance.Kind.CROUCH

var _spawner: PlayerSpawner
var _sync: PlayerStateSync
var _remote: Player
var _figure: PlayerFigure
var _settings: PlayerMovementSettings
var _pose: FigurePoseSettings


func before_each() -> void:
	WorldOrigin.reset()
	_settings = load("res://src/player/default_movement_settings.tres")
	_spawner = SPAWNER_SCRIPT.new()
	_spawner.player_scene = PLAYER_SCENE
	add_child_autofree(_spawner)
	_sync = _spawner.get_state_sync()
	NetManager.host_game(TEST_PORT)
	GameState.add_player(OTHER)
	await wait_process_frames(2)
	_remote = _spawner.get_player(OTHER)
	_figure = _remote.get_node("Body")
	_pose = _figure.settings


func after_each() -> void:
	NetManager.leave_game()
	WorldOrigin.reset()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _report(
	seconds: float, stance: PlayerStance.Kind, velocity: Vector3 = Vector3.ZERO,
	aiming: bool = false,
) -> void:
	var flags: int = PlayerStateFlags.pack(stance, true, aiming, false)
	var start: float = _now()
	while _now() - start < seconds:
		var at: Vector3 = REPORTED_POSITION + velocity * (_now() - start)
		_sync.apply_player_state(OTHER, _now(), at, 0.0, 0.0, flags)
		await wait_process_frames(1)


func _joint(path: String) -> Vector3:
	var node: Node3D = _figure.get_node(path)
	return node.position


func _hand(side: String) -> Vector3:
	var forearm: Node3D = _figure.get_node("Forearm" + side)
	return forearm.global_transform * Vector3(0.0, -_pose.forearm_length, 0.0)


func test_own_body_is_hidden_and_left_alone() -> void:
	var own: PlayerFigure = _spawner.get_local_player().get_node("Body")
	assert_false(own.visible)
	assert_false(own.is_processing())
	assert_true(_figure.visible)
	assert_true(_figure.is_processing())


func test_standing_body_is_upright_with_feet_under_the_hips() -> void:
	await _report(SETTLE_SECONDS, STAND)
	var expected: float = _settings.stand_eye_height - _pose.pelvis_to_eye
	assert_almost_eq(_figure.get_pelvis_height(), expected, 0.01)
	for side: float in [PlayerFigure.LEFT, PlayerFigure.RIGHT]:
		var foot: Vector3 = _figure.get_foot_position(side)
		assert_almost_eq(foot.x, side * _pose.hip_half_width, 0.01)
		assert_almost_eq(foot.y, _pose.ankle_height, 0.01, "feet on the ground")
		assert_almost_eq(foot.z, 0.0, 0.01)


func test_limbs_keep_their_lengths_in_every_pose() -> void:
	await _report(SETTLE_SECONDS, CROUCH, Vector3.FORWARD * _settings.crouch_speed, true)
	for side: String in ["Left", "Right"]:
		var knee: Vector3 = _joint("Shin" + side)
		assert_almost_eq(_joint("Thigh" + side).distance_to(knee), _pose.thigh_length, 0.001)
		assert_almost_eq(knee.distance_to(_joint("Foot" + side)), _pose.shin_length, 0.001)
		var elbow: Vector3 = _joint("Forearm" + side)
		assert_almost_eq(
			_joint("UpperArm" + side).distance_to(elbow), _pose.upper_arm_length, 0.001
		)


func test_crouching_drops_the_hips_and_keeps_the_head_at_the_eyes() -> void:
	await _report(SETTLE_SECONDS, STAND)
	var standing: float = _figure.get_pelvis_height()
	await _report(_settings.crouch_seconds + SETTLE_SECONDS, CROUCH)
	assert_lt(_figure.get_pelvis_height(), standing - 0.4)
	var head: Node3D = _figure.get_node("Pelvis/Spine/Head")
	var eye: Vector3 = _remote.get_eye_position()
	assert_almost_eq(head.global_position.y, eye.y, 0.12, "head is where the player looks from")
	assert_almost_eq(head.global_position.x, eye.x, 0.05)
	assert_almost_eq(head.global_position.z, eye.z, 0.05)
	for side: float in [PlayerFigure.LEFT, PlayerFigure.RIGHT]:
		assert_almost_eq(_figure.get_foot_position(side).y, _pose.ankle_height, 0.01)
	var knee: Vector3 = _joint("ShinLeft")
	assert_lt(knee.z, _joint("ThighLeft").z - 0.1, "knees bend forward")


func test_walking_swings_the_feet_apart_along_the_way_it_moves() -> void:
	var velocity: Vector3 = Vector3.FORWARD * _settings.walk_speed
	var flags: int = PlayerStateFlags.pack(STAND, true, false, false)
	var widest: float = 0.0
	var highest: float = 0.0
	var start: float = _now()
	while _now() - start < 1.2:
		var at: Vector3 = REPORTED_POSITION + velocity * (_now() - start)
		_sync.apply_player_state(OTHER, _now(), at, 0.0, 0.0, flags)
		await wait_process_frames(1)
		var left: Vector3 = _figure.get_foot_position(PlayerFigure.LEFT)
		var right: Vector3 = _figure.get_foot_position(PlayerFigure.RIGHT)
		widest = maxf(widest, absf(left.z - right.z))
		highest = maxf(highest, maxf(left.y, right.y))
	assert_gt(widest, _pose.max_swing, "one foot ahead and one behind")
	assert_gt(highest, _pose.ankle_height + 0.03, "a foot lifts on its way forward")


func test_hands_stay_on_the_weapon_at_the_hip_and_at_the_eye() -> void:
	var weapon: Weapon = _remote.get_node("Head/Camera3D/Weapon")
	var grips: Array[Node3D] = weapon.get_grip_points()
	for aiming: bool in [false, true]:
		await _report(weapon.data.aim_seconds + SETTLE_SECONDS, STAND, Vector3.ZERO, aiming)
		assert_almost_eq(weapon.get_aim_amount(), 1.0 if aiming else 0.0, 0.01)
		assert_lt(_hand("Right").distance_to(grips[0].global_position), 0.03)
		assert_lt(_hand("Left").distance_to(grips[1].global_position), 0.06)
