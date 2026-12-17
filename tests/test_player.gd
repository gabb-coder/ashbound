extends GutTest
## Runs the real player scene on a physics floor.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const FOLLOWER_SCRIPT: GDScript = preload("res://src/world/origin_shift_follower.gd")
const FLOOR_SIZE: Vector3 = Vector3(200.0, 1.0, 200.0)
const REMOTE_PEER_ID: int = 2
const SETTLE_FRAMES: int = 10
## How far spread can carry a shot sideways by the end of its range.
## Widest a shot fired from the hip while standing still may scatter.
const SPREAD_ALLOWANCE_DEGREES: float = 3.0
const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right", &"jump", &"sprint",
	&"fire", &"reload", &"crouch",
]

var _floor: StaticBody3D
var _settings: PlayerMovementSettings


func before_each() -> void:
	WorldOrigin.reset()
	_floor = _make_floor()
	_settings = load("res://src/player/default_movement_settings.tres")


func after_each() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)
	GameState.menu_open = false
	WorldOrigin.reset()


func _make_floor() -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = FLOOR_SIZE
	shape.shape = box
	body.add_child(shape)
	body.add_child(FOLLOWER_SCRIPT.new())
	body.position = Vector3(0.0, -FLOOR_SIZE.y / 2.0, 0.0)
	add_child_autofree(body)
	return body


func _spawn_player(authority: int = NetManager.HOST_PEER_ID) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.set_multiplayer_authority(authority)
	add_child_autofree(player)
	return player


func _weapon_of(player: Player) -> Weapon:
	return player.get_node("Head/Camera3D/Weapon")


func _spawn_grounded_player() -> Player:
	var player: Player = _spawn_player()
	await wait_physics_frames(SETTLE_FRAMES)
	return player


func test_uses_player_body_layer_and_collides_with_world_and_enemies() -> void:
	var player: Player = _spawn_player()
	assert_eq(player.collision_layer, PhysicsLayers.PLAYER_BODY)
	assert_eq(player.collision_mask, PhysicsLayers.WORLD | PhysicsLayers.ENEMY_BODY)


func test_local_player_owns_camera_and_input() -> void:
	var player: Player = _spawn_player()
	assert_true(player.get_node("Head/Camera3D").current)
	assert_true(player.get_node("PlayerInput").is_active())
	assert_true(player.is_physics_processing())


func test_stands_on_floor() -> void:
	var player: Player = await _spawn_grounded_player()
	assert_true(player.is_on_floor())
	assert_almost_eq(player.global_position.y, 0.0, 0.05)


func test_walks_forward_at_walk_speed() -> void:
	var player: Player = await _spawn_grounded_player()
	Input.action_press(&"move_forward")
	await wait_physics_frames(60)
	assert_lt(player.global_position.z, -1.0, "moved along -Z")
	assert_almost_eq(player.global_position.x, 0.0, 0.01)
	assert_almost_eq(player.velocity.z, -_settings.walk_speed, 0.01)


func test_sprints_forward_but_not_backward() -> void:
	var player: Player = await _spawn_grounded_player()
	Input.action_press(&"sprint")
	Input.action_press(&"move_forward")
	await wait_physics_frames(30)
	assert_lt(-player.velocity.z, _settings.sprint_speed, "a sprint takes a run-up")
	await wait_physics_frames(90)
	assert_almost_eq(player.velocity.z, -_settings.sprint_speed, 0.01)
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	await wait_physics_frames(120)
	var backward_speed: float = _settings.walk_speed * _settings.backward_speed_scale
	assert_almost_eq(player.velocity.z, backward_speed, 0.01)


func test_movement_follows_facing() -> void:
	var player: Player = await _spawn_grounded_player()
	player.apply_look(Vector2(PI / 2.0, 0.0))
	Input.action_press(&"move_forward")
	await wait_physics_frames(60)
	assert_gt(player.global_position.x, 1.0, "turning right then walking moves along +X")
	assert_almost_eq(player.global_position.z, 0.0, 0.01)


func test_stops_when_input_released() -> void:
	var player: Player = await _spawn_grounded_player()
	Input.action_press(&"move_forward")
	await wait_physics_frames(60)
	Input.action_release(&"move_forward")
	await wait_physics_frames(3)
	assert_gt(player.velocity.length(), 1.0, "still carrying momentum")
	await wait_physics_frames(30)
	assert_eq(player.velocity, Vector3.ZERO)


func test_jump_leaves_floor_and_lands_again() -> void:
	var player: Player = await _spawn_grounded_player()
	Input.action_press(&"jump")
	var apex: float = 0.0
	for _frame: int in 20:
		await wait_physics_frames(1)
		apex = maxf(apex, player.global_position.y)
	assert_false(player.is_on_floor())
	assert_almost_eq(apex, _settings.jump_height, 0.06, "a standing jump, not a leap")
	Input.action_release(&"jump")
	await wait_physics_frames(60)
	assert_true(player.is_on_floor())
	assert_almost_eq(player.global_position.y, 0.0, 0.05)


func test_look_turns_body_and_tilts_head() -> void:
	var player: Player = _spawn_player()
	player.apply_look(Vector2(0.5, 0.25))
	assert_almost_eq(player.rotation.y, -0.5, 0.0001)
	assert_almost_eq(player.get_pitch(), -0.25, 0.0001)
	assert_eq(player.rotation.x, 0.0, "the body itself never pitches")


func test_pitch_is_clamped() -> void:
	var player: Player = _spawn_player()
	var limit: float = deg_to_rad(player.max_pitch_degrees)
	player.apply_look(Vector2(0.0, 10.0))
	assert_almost_eq(player.get_pitch(), -limit, 0.0001)
	player.apply_look(Vector2(0.0, -20.0))
	assert_almost_eq(player.get_pitch(), limit, 0.0001)


func test_mouse_motion_turns_the_player() -> void:
	var player: Player = _spawn_player()
	var input: PlayerInput = player.get_node("PlayerInput")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.screen_relative = Vector2(100.0, 0.0)
	# What a stretched window reports for the same hand movement. It must not
	# change how far the view turns.
	motion.relative = Vector2(37.0, 0.0)
	input._unhandled_input(motion)
	await wait_process_frames(2)
	assert_almost_eq(player.rotation.y, -100.0 * input.mouse_sensitivity, 0.0001)


func test_origin_shift_keeps_world_position_and_floor() -> void:
	watch_signals(EventBus)
	var player: Player = await _spawn_grounded_player()
	var start: Vector3 = Vector3(WorldOrigin.shift_threshold - 1.0, 0.0, 0.0)
	_floor.global_position += start
	player.global_position = start
	player.apply_look(Vector2(PI / 2.0, 0.0))
	await wait_physics_frames(SETTLE_FRAMES)
	Input.action_press(&"move_forward")
	await wait_physics_frames(40)

	assert_signal_emit_count(EventBus, "world_origin_shifted", 1)
	assert_lt(player.global_position.length(), 10.0, "player is back near the origin")
	assert_gt(player.get_world_position().x, WorldOrigin.shift_threshold)
	assert_true(player.is_on_floor(), "the floor moved with the origin")
	assert_almost_eq(player.velocity.x, _settings.walk_speed, 0.01)


func test_remote_player_ignores_local_input() -> void:
	var player: Player = _spawn_player(REMOTE_PEER_ID)
	var start: Vector3 = player.global_position
	assert_false(player.get_node("Head/Camera3D").current)
	assert_false(player.get_node("PlayerInput").is_active())
	Input.action_press(&"move_forward")
	Input.action_press(&"jump")
	Input.action_press(&"fire")
	await wait_physics_frames(20)
	assert_eq(player.global_position, start)
	assert_eq(player.rotation, Vector3.ZERO)
	assert_eq(_weapon_of(player).ammo_in_magazine, _weapon_of(player).data.magazine_size)


func test_holding_fire_shoots_at_the_weapons_rate() -> void:
	watch_signals(EventBus)
	var player: Player = await _spawn_grounded_player()
	var weapon: Weapon = _weapon_of(player)
	var frames: int = 20
	Input.action_press(&"fire")
	await wait_physics_frames(frames)
	Input.action_release(&"fire")
	var fired: int = weapon.data.magazine_size - weapon.ammo_in_magazine
	var expected: float = frames / 60.0 / weapon.data.seconds_per_shot()
	assert_between(float(fired), expected - 1.0, expected + 1.0)
	assert_signal_emitted(EventBus, "local_ammo_changed")


func test_firing_kicks_the_view_upward() -> void:
	var player: Player = await _spawn_grounded_player()
	Input.action_press(&"fire")
	await wait_physics_frames(10)
	Input.action_release(&"fire")
	await wait_process_frames(5)
	assert_gt(player.get_pitch(), 0.0)


func test_player_tells_the_hud_how_accurate_the_next_shot_is() -> void:
	watch_signals(EventBus)
	var player: Player = await _spawn_grounded_player()
	var weapon: Weapon = player.get_node("Head/Camera3D/Weapon")
	await wait_physics_frames(2)
	assert_signal_emitted(EventBus, "local_spread_changed")
	var at_rest: float = weapon.get_spread_degrees()
	assert_almost_eq(at_rest, weapon.data.spread.hip_degrees, 0.0001)

	Input.action_press(&"fire")
	await wait_physics_frames(2)
	Input.action_release(&"fire")
	var count: int = get_signal_emit_count(EventBus, "local_spread_changed")
	var announced: float = get_signal_parameters(EventBus, "local_spread_changed", count - 1)[0]
	assert_gt(announced, at_rest, "a shot opens it")
	# The weapon steadies after the player's step, so the HUD's number is at
	# most one step of recovery old.
	var one_step: float = weapon.data.spread.recovery_degrees_per_second / 60.0
	assert_almost_eq(announced, weapon.get_spread_degrees(), one_step + 0.0001)


func test_firing_announces_the_round_in_world_coordinates() -> void:
	WorldOrigin.offset = Vector3i(2048, 0, 0)
	watch_signals(EventBus)
	var player: Player = await _spawn_grounded_player()
	var before: float = NetManager.session_time()
	Input.action_press(&"fire")
	await wait_physics_frames(2)
	Input.action_release(&"fire")
	assert_signal_emitted(EventBus, "local_shot_fired")
	var parameters: Array = get_signal_parameters(EventBus, "local_shot_fired", 0)
	var eye: Vector3 = WorldOrigin.to_world(player.get_eye_position())
	assert_almost_eq(parameters[0], eye, Vector3.ONE * 0.01, "from the eye, canonical")
	var spread: float = deg_to_rad(SPREAD_ALLOWANCE_DEGREES)
	assert_lt(parameters[1].angle_to(Vector3.FORWARD), spread, "along the view")
	assert_between(parameters[2], before, NetManager.session_time(), "stamped on the session clock")


func test_remote_player_plays_a_reported_shot_once_it_is_drawn_at_that_moment() -> void:
	WorldOrigin.offset = Vector3i(2048, 0, 0)
	var player: Player = _spawn_player(REMOTE_PEER_ID)
	var weapon: Weapon = _weapon_of(player)
	# Rounds launched are counted, not tracers on screen: a streak left by
	# an earlier test may burn out while this one waits.
	watch_signals(Combat.rounds)
	var now: float = NetManager.local_time()
	player.push_remote_state(now, now, Vector3(2050.0, 0.0, 0.0), 0.0, 0.0, 0)
	var shot: Shot = Shot.create(
		Vector3(2050.0, 1.6, 0.0), Vector3.FORWARD, now, weapon.data, REMOTE_PEER_ID
	)
	player.show_remote_shot(shot, now)
	await wait_process_frames(2)
	assert_false(weapon.is_showing_muzzle_flash(), "the figure is drawn a moment in the past")
	assert_signal_emit_count(Combat.rounds, "round_launched", 0)
	await wait_seconds(player.remote_interpolation_delay + 0.1)
	assert_signal_emit_count(Combat.rounds, "round_launched", 1)
	assert_eq(weapon.ammo_in_magazine, weapon.data.magazine_size, "no round is used")
	Combat.rounds.clear()


func test_reload_input_starts_a_reload() -> void:
	watch_signals(EventBus)
	var player: Player = await _spawn_grounded_player()
	Input.action_press(&"fire")
	await wait_physics_frames(3)
	Input.action_release(&"fire")
	Input.action_press(&"reload")
	await wait_physics_frames(3)
	assert_true(_weapon_of(player).is_reloading())
	assert_signal_emitted_with_parameters(EventBus, "local_reload_changed", [true])


func test_open_menu_stops_movement_look_and_fire() -> void:
	var player: Player = await _spawn_grounded_player()
	var weapon: Weapon = _weapon_of(player)
	var full: int = weapon.data.magazine_size
	GameState.menu_open = true

	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.screen_relative = Vector2(100.0, 0.0)
	player.get_node("PlayerInput")._unhandled_input(motion)
	Input.action_press(&"move_forward")
	Input.action_press(&"fire")
	await wait_physics_frames(10)
	assert_eq(player.rotation.y, 0.0, "mouse movement is ignored")
	assert_almost_eq(player.global_position.z, 0.0, 0.001, "movement keys are ignored")
	assert_eq(weapon.ammo_in_magazine, full, "fire is ignored")

	Input.action_press(&"jump")
	Input.action_press(&"reload")
	await wait_physics_frames(3)
	assert_true(player.is_on_floor(), "jump is ignored")
	assert_false(weapon.is_reloading(), "reload is ignored")


func test_closing_the_menu_gives_control_back_without_firing() -> void:
	var player: Player = await _spawn_grounded_player()
	var weapon: Weapon = _weapon_of(player)
	var full: int = weapon.data.magazine_size
	GameState.menu_open = true
	Input.action_press(&"fire")
	await wait_physics_frames(2)

	GameState.menu_open = false
	Input.action_press(&"move_forward")
	await wait_physics_frames(10)
	assert_lt(player.global_position.z, -0.1, "movement works again")
	assert_eq(weapon.ammo_in_magazine, full, "the click that closed the menu does not fire")

	Input.action_release(&"fire")
	await wait_physics_frames(2)
	Input.action_press(&"fire")
	await wait_physics_frames(3)
	assert_lt(weapon.ammo_in_magazine, full, "the next press fires")


func test_player_falls_while_the_menu_is_open() -> void:
	var player: Player = _spawn_player()
	player.global_position = Vector3(0.0, 3.0, 0.0)
	GameState.menu_open = true
	await wait_physics_frames(SETTLE_FRAMES)
	assert_lt(player.global_position.y, 3.0, "the game keeps running behind the menu")
