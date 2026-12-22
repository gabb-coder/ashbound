extends TerrainWalkCase
## Putting the player somewhere: the ground is there first, it arrives at
## rest and in the middle of nothing, and the guard lifts it out should it
## ever be under the ground.


func test_the_ground_is_there_before_the_player() -> void:
	arrive(BROW, Vector2.UP)
	await ticks(20)
	var far: Vector3 = on_ground(Vector2i(-40, 30)) + Vector3.UP * 0.2
	player.place(far)
	assert_true(manager.has_chunk(Vector2i(-40, 30)))
	assert_eq(GameState.get_player_position(LOCAL), far, "everything else knows at once")
	assert_almost_eq(player.get_world_position(), far, Vector3.ONE * 0.01)
	await ticks(2 * TICKS)
	assert_between(clearance(), -0.05, 0.3)
	assert_true(player.is_grounded())
	assert_eq(manager.late_builds, 0)


func test_a_player_that_is_put_somewhere_arrives_at_rest_and_standing() -> void:
	arrive(BROW + Vector2(0.0, -12.0), Vector2.UP)
	await ticks(TICKS)
	assert_eq(player.get_movement_state().stance, PlayerStance.Kind.SLIDE)
	player.place(on_ground(Vector2i(5, -2)))
	assert_eq(player.velocity, Vector3.ZERO)
	await ticks(2)
	assert_ne(player.get_movement_state().stance, PlayerStance.Kind.SLIDE)


func test_a_spawn_the_host_assigns_lands_on_ground() -> void:
	stream()
	var spawner: PlayerSpawner = load("res://src/net/player_spawner.gd").new()
	spawner.player_scene = PLAYER_SCENE
	add_child_autofree(spawner)
	assert_eq(NetManager.join_game("127.0.0.1", 47797), OK)
	var local_player: Player = spawner.get_local_player()
	spawner._players[NetManager.local_peer_id()] = local_player
	var point: Vector3 = on_ground(Vector2i(8, 12))
	spawner._assigned_spawn_point = point
	spawner._place_on_assigned_spawn_point()
	assert_true(manager.has_chunk(Vector2i(8, 12)))
	assert_almost_eq(local_player.get_world_position(), point, Vector3.ONE * 0.01)


func test_a_respawn_lands_on_ground() -> void:
	arrive(BROW, Vector2.UP)
	await ticks(5)
	var point: Vector3 = on_ground(Vector2i(8, 12))
	EventBus.player_respawned.emit(LOCAL, point)
	assert_true(manager.has_chunk(Vector2i(8, 12)))
	assert_almost_eq(player.get_world_position(), point, Vector3.ONE * 0.01)


func test_a_player_that_fell_through_is_put_back() -> void:
	arrive(on_flat(), Vector2.UP)
	await ticks(TICKS)
	var under: Vector3 = player.get_world_position() + Vector3.DOWN * 3.0
	player.global_position = WorldOrigin.to_local(under)
	await ticks(3)
	assert_gt(clearance(), -0.05)
	await ticks(TICKS)
	assert_true(player.is_grounded())
	assert_between(clearance(), -0.05, 0.3)


func test_the_guard_leaves_a_player_on_the_ground_alone() -> void:
	arrive(BROW, Vector2(0.0, -1.0))
	var guard: GroundGuard = player.get_node(^"GroundGuard")
	guard.set_down_height = 50.0
	hold(&"move_forward")
	hold(&"sprint")
	for _tick: int in 8 * TICKS:
		await get_tree().physics_frame
		if clearance() > 10.0:
			fail_test("lifted")
			break
	assert_gt(player.get_world_position().y, -100.0)


func test_another_world_puts_the_player_on_its_ground() -> void:
	arrive(on_flat(), Vector2.UP)
	await ticks(TICKS)
	var other: int = SEED
	# A world whose ground is higher here, so that it covers the player.
	while GroundFixtures.ground(other).ground_height(on_flat().x, on_flat().y) < 5.0 + height_at(
		on_flat()
	):
		other += 1
	GameState.ground_seed = other
	await ticks(5)
	assert_between(clearance(), -0.05, 1.0)
	await ticks(2 * TICKS)
	assert_gt(clearance(), -0.05)


func test_without_streamed_ground_the_player_is_only_moved() -> void:
	player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.place(Vector3(3.0, -50.0, 4.0))
	assert_eq(player.global_position, Vector3(3.0, -50.0, 4.0))
	await ticks(3)
	assert_lt(player.global_position.y, -50.0, "and nothing puts it back")


## A place on gentle ground, canonical x and z.
func on_flat() -> Vector2:
	return Vector2(350.0, 60.0)
