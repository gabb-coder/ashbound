extends GutTest
## Spawning and state handling on one peer. Movement actually crossing the
## network, and the local player being swapped when this peer joins or leaves
## someone else's session, are covered by tests/manual/sync_smoke.sh.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const SPAWNER_SCRIPT: GDScript = preload("res://src/net/player_spawner.gd")
const TEST_PORT: int = 47782
const HOST: int = NetManager.HOST_PEER_ID
const OTHER: int = 5
const THIRD: int = 9
const NEWCOMER: int = 12
const SHOT_END: Vector3 = Vector3(4.0, 1.0, -20.0)
const FLOOD_SHOTS: int = 20
const REPORTED_POSITION: Vector3 = Vector3(12.0, 0.0, -7.0)

var _spawner: PlayerSpawner


func before_each() -> void:
	WorldOrigin.reset()
	_spawner = SPAWNER_SCRIPT.new()
	_spawner.player_scene = PLAYER_SCENE
	add_child_autofree(_spawner)


func after_each() -> void:
	NetManager.leave_game()
	WorldOrigin.reset()


func _wait_for_refresh() -> void:
	await wait_process_frames(2)


func _count_tracers() -> int:
	var count: int = 0
	for child: Node in get_tree().root.get_children():
		count += 1 if child is Tracer else 0
	return count


func _host_with_remote_player() -> Player:
	NetManager.host_game(TEST_PORT)
	GameState.add_player(OTHER)
	await _wait_for_refresh()
	return _spawner.get_player(OTHER)


func _wait_past_interpolation(player: Player) -> void:
	await wait_seconds(player.remote_interpolation_delay + 0.1)


func test_offline_there_is_one_local_player() -> void:
	assert_eq(_spawner.player_count(), 1)
	var player: Player = _spawner.get_player(HOST)
	assert_true(player.is_local())
	assert_eq(_spawner.get_local_player(), player)
	assert_true(player.get_node("Head/Camera3D").current)
	assert_false(player.get_node("Body").visible, "you do not see your own body")


func test_hosting_keeps_the_same_local_player() -> void:
	var before: Player = _spawner.get_local_player()
	NetManager.host_game(TEST_PORT)
	await _wait_for_refresh()
	assert_eq(_spawner.get_local_player(), before)
	assert_eq(_spawner.player_count(), 1)


func test_stopping_hosting_keeps_the_same_local_player() -> void:
	NetManager.host_game(TEST_PORT)
	await _wait_for_refresh()
	var before: Player = _spawner.get_local_player()
	NetManager.leave_game()
	await _wait_for_refresh()
	assert_eq(_spawner.get_local_player(), before)


func test_peer_joining_spawns_a_remote_player() -> void:
	NetManager.host_game(TEST_PORT)
	GameState.add_player(OTHER)
	await _wait_for_refresh()
	assert_eq(_spawner.player_count(), 2)
	var remote: Player = _spawner.get_player(OTHER)
	assert_false(remote.is_local())
	assert_eq(remote.get_multiplayer_authority(), OTHER)
	assert_false(remote.get_node("Head/Camera3D").current)
	assert_true(remote.get_node("Body").visible)
	assert_false(remote.get_node("PlayerInput").is_active())
	assert_ne(remote.global_position, _spawner.get_local_player().global_position)


func test_host_gives_each_peer_its_own_spawn_slot() -> void:
	NetManager.host_game(TEST_PORT)
	GameState.add_player(OTHER)
	GameState.add_player(THIRD)
	assert_eq(_spawner.get_spawn_slot(HOST), 0)
	assert_eq(_spawner.get_spawn_slot(OTHER), 1)
	assert_eq(_spawner.get_spawn_slot(THIRD), 2)


func test_a_freed_spawn_slot_is_given_to_the_next_peer() -> void:
	NetManager.host_game(TEST_PORT)
	GameState.add_player(OTHER)
	GameState.add_player(THIRD)
	GameState.remove_player(OTHER)
	GameState.add_player(NEWCOMER)
	assert_eq(_spawner.get_spawn_slot(OTHER), PlayerSpawner.NO_SLOT)
	assert_eq(_spawner.get_spawn_slot(NEWCOMER), 1)
	assert_eq(_spawner.get_spawn_slot(THIRD), 2)


func test_spawn_slots_are_forgotten_when_the_session_ends() -> void:
	NetManager.host_game(TEST_PORT)
	GameState.add_player(OTHER)
	NetManager.leave_game()
	await _wait_for_refresh()
	assert_eq(_spawner.get_spawn_slot(HOST), PlayerSpawner.NO_SLOT)
	assert_eq(_spawner.get_spawn_slot(OTHER), PlayerSpawner.NO_SLOT)


func test_no_spawn_slots_are_handed_out_offline() -> void:
	assert_eq(_spawner.get_spawn_slot(HOST), PlayerSpawner.NO_SLOT)


func test_peer_leaving_removes_its_player_and_position() -> void:
	NetManager.host_game(TEST_PORT)
	GameState.add_player(OTHER)
	await _wait_for_refresh()
	_spawner.apply_player_state(OTHER, REPORTED_POSITION, 0.0, 0.0)
	assert_true(GameState.has_player_position(OTHER))
	GameState.remove_player(OTHER)
	await _wait_for_refresh()
	assert_eq(_spawner.player_count(), 1)
	assert_null(_spawner.get_player(OTHER))
	assert_false(GameState.has_player_position(OTHER))


func test_reported_state_moves_the_remote_player() -> void:
	NetManager.host_game(TEST_PORT)
	GameState.add_player(OTHER)
	await _wait_for_refresh()
	var remote: Player = _spawner.get_player(OTHER)
	_spawner.apply_player_state(OTHER, REPORTED_POSITION, 1.2, -0.3)
	assert_eq(GameState.get_player_position(OTHER), REPORTED_POSITION)
	await _wait_past_interpolation(remote)
	assert_almost_eq(remote.global_position, REPORTED_POSITION, Vector3.ONE * 0.001)
	assert_almost_eq(remote.get_yaw(), 1.2, 0.001)
	assert_almost_eq(remote.get_pitch(), -0.3, 0.001)


func test_remote_player_is_placed_relative_to_this_peers_origin() -> void:
	NetManager.host_game(TEST_PORT)
	GameState.add_player(OTHER)
	await _wait_for_refresh()
	var remote: Player = _spawner.get_player(OTHER)
	_spawner.apply_player_state(OTHER, Vector3(2060.0, 0.0, -7.0), 0.0, 0.0)
	WorldOrigin.offset = Vector3i(2048, 0, 0)
	await _wait_past_interpolation(remote)
	assert_almost_eq(remote.global_position, Vector3(12.0, 0.0, -7.0), Vector3.ONE * 0.001)


func test_nobody_can_move_this_peers_own_player() -> void:
	var local_player: Player = _spawner.get_local_player()
	var before: Vector3 = local_player.global_position
	_spawner.apply_player_state(HOST, REPORTED_POSITION, 1.0, 0.0)
	await _wait_past_interpolation(local_player)
	assert_almost_eq(local_player.global_position.x, before.x, 0.001)
	assert_almost_eq(local_player.get_yaw(), 0.0, 0.001)


func test_state_from_unknown_peers_and_bad_numbers_is_ignored() -> void:
	NetManager.host_game(TEST_PORT)
	GameState.add_player(OTHER)
	await _wait_for_refresh()
	_spawner.apply_player_state(THIRD, REPORTED_POSITION, 0.0, 0.0)
	_spawner.apply_player_state(OTHER, Vector3(NAN, 0.0, 0.0), 0.0, 0.0)
	_spawner.apply_player_state(OTHER, REPORTED_POSITION, INF, 0.0)
	assert_false(GameState.has_player_position(THIRD))
	assert_false(GameState.has_player_position(OTHER))


func test_local_player_reports_its_own_position() -> void:
	await wait_physics_frames(3)
	var local_player: Player = _spawner.get_local_player()
	assert_true(GameState.has_player_position(HOST))
	assert_almost_eq(
		GameState.get_player_position(HOST), local_player.get_world_position(),
		Vector3.ONE * 0.1,
	)


func test_reported_shot_is_drawn_from_the_remote_player() -> void:
	var remote: Player = await _host_with_remote_player()
	var before: int = _count_tracers()
	_spawner.apply_remote_shot(OTHER, SHOT_END, true)
	assert_eq(_count_tracers(), before + 1)
	assert_true(remote.get_node("Head/Camera3D/Weapon").is_showing_muzzle_flash())


func test_shots_for_unknown_peers_or_this_peers_own_player_are_ignored() -> void:
	await _host_with_remote_player()
	var before: int = _count_tracers()
	_spawner.apply_remote_shot(THIRD, SHOT_END, true)
	_spawner.apply_remote_shot(HOST, SHOT_END, true)
	assert_eq(_count_tracers(), before)


func test_shots_with_bad_numbers_or_beyond_the_weapons_reach_are_ignored() -> void:
	var remote: Player = await _host_with_remote_player()
	var too_far: float = remote.get_weapon_data().max_range + _spawner.shot_range_tolerance + 1.0
	var before: int = _count_tracers()
	_spawner.apply_remote_shot(OTHER, Vector3(NAN, 0.0, 0.0), true)
	_spawner.apply_remote_shot(OTHER, Vector3(INF, 0.0, 0.0), true)
	_spawner.apply_remote_shot(OTHER, remote.global_position + Vector3.FORWARD * too_far, true)
	assert_eq(_count_tracers(), before)


func test_shots_reported_faster_than_the_weapon_fires_are_dropped() -> void:
	await _host_with_remote_player()
	var before: int = _count_tracers()
	for _shot: int in FLOOD_SHOTS:
		_spawner.apply_remote_shot(OTHER, SHOT_END, false)
	assert_eq(_count_tracers(), before + int(ClaimRateLimiter.BURST_SHOTS))
