extends GutTest
## What one peer does with the movement, stance and shots other peers report
## for their players. State actually crossing the network, through a clean
## and a poor connection, is covered by tests/manual/sync_smoke.sh.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const SPAWNER_SCRIPT: GDScript = preload("res://src/net/player_spawner.gd")
const TEST_PORT: int = 47784
const HOST: int = NetManager.HOST_PEER_ID
const OTHER: int = 5
const THIRD: int = 9
const FLOOD_SHOTS: int = 20
## More shots than the limiter's reserve, fired at the weapon's own rate.
const BUNCHED_SHOTS: int = 9
const REPORTED_POSITION: Vector3 = Vector3(12.0, 0.0, -7.0)
const FLOOR_SIZE: Vector3 = Vector3(80.0, 1.0, 80.0)
const SETTLE_SECONDS: float = 0.25
const STAND: PlayerStance.Kind = PlayerStance.Kind.STAND
const CROUCH: PlayerStance.Kind = PlayerStance.Kind.CROUCH
const SPRINT: PlayerStance.Kind = PlayerStance.Kind.SPRINT

var _spawner: PlayerSpawner
var _sync: PlayerStateSync
var _settings: PlayerMovementSettings


func before_each() -> void:
	WorldOrigin.reset()
	_settings = load("res://src/player/default_movement_settings.tres")
	var ground: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = FLOOR_SIZE
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3.DOWN * FLOOR_SIZE.y / 2.0
	add_child_autofree(ground)
	_spawner = SPAWNER_SCRIPT.new()
	_spawner.player_scene = PLAYER_SCENE
	add_child_autofree(_spawner)
	_sync = _spawner.get_state_sync()


func after_each() -> void:
	Input.action_release(&"crouch")
	NetManager.leave_game()
	WorldOrigin.reset()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _count_tracers() -> int:
	var count: int = 0
	for child: Node in get_tree().root.get_children():
		count += 1 if child is Tracer else 0
	return count


func _host_with_remote_player() -> Player:
	NetManager.host_game(TEST_PORT)
	GameState.add_player(OTHER)
	await wait_process_frames(2)
	return _spawner.get_player(OTHER)


func _flags(stance: PlayerStance.Kind, aiming: bool = false, reloading: bool = false) -> int:
	return PlayerStateFlags.pack(stance, true, aiming, reloading)


## Reports a steady stream of updates for the other player, as its own peer
## would, for `seconds`. It moves at `velocity` from the reported position.
func _report(seconds: float, flags: int, velocity: Vector3 = Vector3.ZERO) -> void:
	var start: float = _now()
	while _now() - start < seconds:
		var at: Vector3 = REPORTED_POSITION + velocity * (_now() - start)
		_sync.apply_player_state(OTHER, _now(), at, 0.0, 0.0, flags)
		await wait_process_frames(1)


func _wait_past_interpolation(player: Player) -> void:
	await wait_seconds(player.remote_interpolation_delay + 0.1)


func test_the_host_keeps_reported_positions_as_a_trail_with_the_stance_height() -> void:
	await _host_with_remote_player()
	var sent_at: float = _now()
	var crouched_at: Vector3 = REPORTED_POSITION + Vector3.RIGHT
	_sync.apply_player_state(OTHER, sent_at, REPORTED_POSITION, 0.0, 0.0, _flags(STAND))
	_sync.apply_player_state(OTHER, sent_at + 0.05, crouched_at, 0.0, 0.0, _flags(CROUCH))
	var standing: Dictionary = Combat.lag_compensation.trails.sample(OTHER, sent_at)
	var crouched: Dictionary = Combat.lag_compensation.trails.sample(OTHER, sent_at + 0.05)
	assert_eq(standing[PlayerTrails.FEET], REPORTED_POSITION)
	assert_almost_eq(standing[PlayerTrails.HEIGHT], _settings.stand_height, 1e-4)
	assert_eq(crouched[PlayerTrails.FEET], crouched_at)
	assert_almost_eq(crouched[PlayerTrails.HEIGHT], _settings.crouch_height, 1e-4)


func test_reported_state_moves_the_remote_player() -> void:
	var remote: Player = await _host_with_remote_player()
	_sync.apply_player_state(OTHER, _now(), REPORTED_POSITION, 1.2, -0.3, _flags(STAND))
	assert_eq(GameState.get_player_position(OTHER), REPORTED_POSITION)
	await _wait_past_interpolation(remote)
	assert_almost_eq(remote.global_position, REPORTED_POSITION, Vector3.ONE * 0.001)
	assert_almost_eq(remote.get_yaw(), 1.2, 0.001)
	assert_almost_eq(remote.get_pitch(), -0.3, 0.001)


func test_remote_player_is_placed_relative_to_this_peers_origin() -> void:
	var remote: Player = await _host_with_remote_player()
	_sync.apply_player_state(OTHER, _now(), Vector3(2060.0, 0.0, -7.0), 0.0, 0.0, _flags(STAND))
	WorldOrigin.offset = Vector3i(2048, 0, 0)
	await _wait_past_interpolation(remote)
	assert_almost_eq(remote.global_position, Vector3(12.0, 0.0, -7.0), Vector3.ONE * 0.001)


func test_nobody_can_move_this_peers_own_player() -> void:
	var local_player: Player = _spawner.get_local_player()
	var before: Vector3 = local_player.global_position
	_sync.apply_player_state(HOST, _now(), REPORTED_POSITION, 1.0, 0.0, _flags(CROUCH))
	await _wait_past_interpolation(local_player)
	assert_almost_eq(local_player.global_position.x, before.x, 0.001)
	assert_almost_eq(local_player.get_yaw(), 0.0, 0.001)
	assert_eq(local_player.get_movement_state().stance, STAND)


func test_state_from_unknown_peers_and_bad_numbers_is_ignored() -> void:
	await _host_with_remote_player()
	_sync.apply_player_state(THIRD, _now(), REPORTED_POSITION, 0.0, 0.0, 0)
	_sync.apply_player_state(OTHER, _now(), Vector3(NAN, 0.0, 0.0), 0.0, 0.0, 0)
	_sync.apply_player_state(OTHER, _now(), REPORTED_POSITION, INF, 0.0, 0)
	_sync.apply_player_state(OTHER, NAN, REPORTED_POSITION, 0.0, 0.0, 0)
	assert_false(GameState.has_player_position(THIRD))
	assert_false(GameState.has_player_position(OTHER))


func test_a_reported_crouch_lowers_the_remote_player_over_time() -> void:
	var remote: Player = await _host_with_remote_player()
	var collider: CollisionShape3D = remote.get_node("CollisionShape3D")
	var capsule: CapsuleShape3D = collider.shape
	await _report(SETTLE_SECONDS, _flags(STAND))
	assert_almost_eq(capsule.height, _settings.stand_height, 0.01)
	assert_almost_eq(remote.get_eye_position().y, _settings.stand_eye_height, 0.01)

	await _report(remote.remote_interpolation_delay + 0.05, _flags(CROUCH))
	assert_gt(capsule.height, _settings.crouch_height + 0.1, "it does not snap down")
	await _report(_settings.crouch_seconds + SETTLE_SECONDS, _flags(CROUCH))
	assert_almost_eq(capsule.height, _settings.crouch_height, 0.01)
	assert_almost_eq(collider.position.y, _settings.crouch_height / 2.0, 0.01)
	assert_almost_eq(remote.get_eye_position().y, _settings.crouch_eye_height, 0.01)
	assert_almost_eq(remote.get_node("Head").position.y, _settings.crouch_eye_height, 0.01)
	assert_eq(remote.get_movement_state().stance, CROUCH)

	await _report(_settings.crouch_seconds + remote.remote_interpolation_delay + 0.2, _flags(STAND))
	assert_almost_eq(capsule.height, _settings.stand_height, 0.01)


func test_reported_aiming_brings_the_remote_weapon_to_the_eye() -> void:
	var remote: Player = await _host_with_remote_player()
	var weapon: Weapon = remote.get_node("Head/Camera3D/Weapon")
	await _report(SETTLE_SECONDS, _flags(STAND))
	assert_almost_eq(weapon.get_aim_amount(), 0.0, 0.01)
	await _report(weapon.data.aim_seconds + SETTLE_SECONDS + 0.2, _flags(STAND, true))
	assert_almost_eq(weapon.get_aim_amount(), 1.0, 0.01)
	assert_almost_eq(remote.get_movement_state().aim_amount, 1.0, 0.01)


func test_a_reported_sprint_lowers_the_remote_weapon_and_strides() -> void:
	var remote: Player = await _host_with_remote_player()
	var weapon: Weapon = remote.get_node("Head/Camera3D/Weapon")
	var run: Vector3 = Vector3.FORWARD * _settings.sprint_speed
	await _report(0.8, _flags(SPRINT), run)
	var state: MovementState = remote.get_movement_state()
	assert_almost_eq(state.get_horizontal_speed(), _settings.sprint_speed, 0.5)
	assert_gt(state.sprint_share, 0.8)
	assert_gt(weapon.get_lowered_amount(), 0.9)
	assert_gt(state.step_count, 0, "it took steps as it ran")


func test_a_reported_reload_drops_the_remote_weapon() -> void:
	var remote: Player = await _host_with_remote_player()
	var viewmodel: Node3D = remote.get_node("Head/Camera3D/Weapon/Viewmodel")
	await _report(SETTLE_SECONDS, _flags(STAND))
	var ready_height: float = viewmodel.position.y
	await _report(0.6, _flags(STAND, false, true))
	assert_lt(viewmodel.position.y, ready_height - 0.02)


func test_remote_weapon_is_held_at_the_shoulder_and_own_weapon_is_not_moved() -> void:
	var remote: Player = await _host_with_remote_player()
	var own: Player = _spawner.get_local_player()
	var remote_weapon: Node3D = remote.get_node("Head/Camera3D/Weapon")
	var own_weapon: Node3D = own.get_node("Head/Camera3D/Weapon")
	assert_eq(remote_weapon.position, remote.remote_weapon_offset)
	assert_ne(own_weapon.position, own.remote_weapon_offset)


func test_own_player_reports_its_stance() -> void:
	var own: Player = _spawner.get_local_player()
	await wait_physics_frames(20)
	assert_eq(PlayerStateFlags.stance_of(own.get_state_flags()), STAND)
	assert_true(PlayerStateFlags.is_on_floor(own.get_state_flags()))
	Input.action_press(&"crouch")
	await wait_physics_frames(5)
	assert_eq(PlayerStateFlags.stance_of(own.get_state_flags()), CROUCH)
	assert_false(PlayerStateFlags.is_aiming(own.get_state_flags()))


## Reports a shot from `peer_id`'s player, fired just now from its eye. The
## other player is first heard from at the reported position, since a shot
## is only believed from near where its player is known to be.
func _report_shot(peer_id: int, origin: Vector3 = REPORTED_POSITION + Vector3.UP * 1.6) -> void:
	_sync.apply_player_state(OTHER, _now(), REPORTED_POSITION, 0.0, 0.0, _flags(STAND))
	_sync.apply_remote_shot(peer_id, origin, Vector3.FORWARD, NetManager.session_time())


## Lets the remote player be drawn up to the moment its shots were fired.
func _play_reported_shots(remote: Player) -> void:
	await wait_seconds(remote.remote_interpolation_delay + 0.1)


func test_reported_shot_is_flown_from_the_remote_player() -> void:
	var remote: Player = await _host_with_remote_player()
	var before: int = _count_tracers()
	_report_shot(OTHER)
	await _play_reported_shots(remote)
	assert_eq(_count_tracers(), before + 1)
	Combat.rounds.clear()


func test_shots_for_unknown_peers_or_this_peers_own_player_are_ignored() -> void:
	var remote: Player = await _host_with_remote_player()
	var before: int = _count_tracers()
	_report_shot(THIRD)
	_report_shot(HOST)
	await _play_reported_shots(remote)
	assert_eq(_count_tracers(), before)


func test_shots_with_bad_numbers_or_from_far_from_their_player_are_ignored() -> void:
	var remote: Player = await _host_with_remote_player()
	var before: int = _count_tracers()
	var eye: Vector3 = REPORTED_POSITION + Vector3.UP * 1.6
	var now: float = NetManager.session_time()
	_sync.apply_player_state(OTHER, _now(), REPORTED_POSITION, 0.0, 0.0, _flags(STAND))
	_sync.apply_remote_shot(OTHER, Vector3(NAN, 0.0, 0.0), Vector3.FORWARD, now)
	_sync.apply_remote_shot(OTHER, eye, Vector3(INF, 0.0, 0.0), now)
	_sync.apply_remote_shot(OTHER, eye, Vector3.FORWARD * 3.0, now)
	_sync.apply_remote_shot(OTHER, eye, Vector3.FORWARD, NAN)
	_report_shot(OTHER, eye + Vector3.RIGHT * (_sync.shot_origin_tolerance + 1.0))
	await _play_reported_shots(remote)
	assert_eq(_count_tracers(), before)


func test_shots_stamped_with_a_time_that_has_not_come_or_long_gone_are_ignored() -> void:
	var remote: Player = await _host_with_remote_player()
	watch_signals(Combat.rounds)
	var eye: Vector3 = REPORTED_POSITION + Vector3.UP * 1.6
	var now: float = NetManager.session_time()
	_sync.apply_player_state(OTHER, _now(), REPORTED_POSITION, 0.0, 0.0, _flags(STAND))
	_sync.apply_remote_shot(OTHER, eye, Vector3.FORWARD, now + 1.0)
	_sync.apply_remote_shot(OTHER, eye, Vector3.FORWARD, now - 30.0)
	await _play_reported_shots(remote)
	assert_signal_emit_count(Combat.rounds, "round_launched", 0)


func test_a_burst_that_arrives_all_at_once_is_shown_in_full() -> void:
	var remote: Player = await _host_with_remote_player()
	watch_signals(Combat.rounds)
	var eye: Vector3 = REPORTED_POSITION + Vector3.UP * 1.6
	var per_shot: float = remote.get_weapon_data().seconds_per_shot()
	var now: float = NetManager.session_time()
	_sync.apply_player_state(OTHER, _now(), REPORTED_POSITION, 0.0, 0.0, _flags(STAND))
	for shot: int in BUNCHED_SHOTS:
		var fired_at: float = now - (BUNCHED_SHOTS - 1 - shot) * per_shot
		_sync.apply_remote_shot(OTHER, eye, Vector3.FORWARD, fired_at)
	await _play_reported_shots(remote)
	assert_signal_emit_count(Combat.rounds, "round_launched", BUNCHED_SHOTS)
	Combat.rounds.clear()


func test_shots_reported_faster_than_the_weapon_fires_are_dropped() -> void:
	var remote: Player = await _host_with_remote_player()
	remote.get_weapon_data().tracer_every = 1
	var before: int = _count_tracers()
	for _shot: int in FLOOD_SHOTS:
		_report_shot(OTHER)
	await _play_reported_shots(remote)
	assert_eq(_count_tracers(), before + int(ClaimRateLimiter.BURST_SHOTS))
	remote.get_weapon_data().tracer_every = 3
	Combat.rounds.clear()
