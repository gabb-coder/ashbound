extends GutTest
## Spawning players on one peer. What peers tell each other about their
## players is in test_player_state_sync.gd; the local player being swapped
## when this peer joins or leaves someone else's session is covered by
## tests/manual/sync_smoke.sh.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const SPAWNER_SCRIPT: GDScript = preload("res://src/net/player_spawner.gd")
const TEST_PORT: int = 47782
const HOST: int = NetManager.HOST_PEER_ID
const OTHER: int = 5
const THIRD: int = 9
const NEWCOMER: int = 12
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
	_spawner.get_state_sync().apply_player_state(
		OTHER, NetManager.session_time(), REPORTED_POSITION, 0.0, 0.0, 0
	)
	assert_true(GameState.has_player_position(OTHER))
	GameState.remove_player(OTHER)
	await _wait_for_refresh()
	assert_eq(_spawner.player_count(), 1)
	assert_null(_spawner.get_player(OTHER))
	assert_false(GameState.has_player_position(OTHER))


func test_local_player_reports_its_own_position() -> void:
	await wait_physics_frames(3)
	var local_player: Player = _spawner.get_local_player()
	assert_true(GameState.has_player_position(HOST))
	assert_almost_eq(
		GameState.get_player_position(HOST), local_player.get_world_position(),
		Vector3.ONE * 0.1,
	)


func test_state_sync_sits_under_the_same_name_on_every_peer() -> void:
	var sync: PlayerStateSync = _spawner.get_state_sync()
	assert_eq(sync.get_parent(), _spawner)
	assert_eq(sync.name, PlayerSpawner.STATE_SYNC_NAME)
	assert_eq(_spawner.get_node(NodePath(PlayerSpawner.STATE_SYNC_NAME)), sync)


func test_a_story_starts_south_of_the_arch_and_only_at_its_walk_in() -> void:
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")
	var spawner: PlayerSpawner = SPAWNER_SCRIPT.new()
	spawner.player_scene = PLAYER_SCENE
	add_child_autofree(spawner)
	var player: Player = spawner.get_local_player()
	assert_eq(player.get_world_position(), Vector3(-10.0, 0.0, 100.0))
	assert_almost_eq(-player.global_basis.z, Vector3.FORWARD, Vector3.ONE * 0.001, "to the arch")
	assert_eq(spawner._slot_position(3), Vector3(-4.0, 0.0, 100.0))
	Story.state.apply({StoryState.STEP: &"lid_two"})
	assert_eq(spawner._slot_position(3), Vector3(6.0, 0.0, 0.0), "later on, as in free roam")
	Story.state.apply({StoryState.STEP: &"walk_in"})
	GameState.world_kind = GameState.WorldKind.FREE
	assert_eq(spawner._slot_position(3), Vector3(6.0, 0.0, 0.0))
	Story.state = StoryState.new()


func test_in_a_later_chapter_a_slot_is_where_the_crew_starts_or_would_wake() -> void:
	var places: ChapterPlaces = ChapterData.named("ch2").places
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryChapters.prepared(&"ch2")
	assert_eq(_spawner._slot_position(2), places.start[2])
	Story.state.apply({StoryState.STEP: &"house", &"man.five": &"up", &"cue.at_five": StoryCue.FIRED})
	assert_eq(_spawner._slot_position(2), StoryStarts.wake(2))
	assert_ne(_spawner._slot_position(2), places.start[2])
	GameState.world_kind = GameState.WorldKind.FREE
	Story.state = StoryState.new()
