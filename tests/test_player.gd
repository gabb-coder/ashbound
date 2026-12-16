extends GutTest
## Runs the real player scene on a physics floor.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const FOLLOWER_SCRIPT: GDScript = preload("res://src/world/origin_shift_follower.gd")
const FLOOR_SIZE: Vector3 = Vector3(200.0, 1.0, 200.0)
const REMOTE_PEER_ID: int = 2
const SETTLE_FRAMES: int = 10
const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right", &"jump", &"sprint",
	&"fire", &"reload",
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


func _send_key_action(player: Player, action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	player.get_node("PlayerInput")._unhandled_input(event)


func _click(player: Player) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	player.get_node("PlayerInput")._unhandled_input(event)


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
	await wait_physics_frames(30)
	assert_lt(player.global_position.z, -1.0, "moved along -Z")
	assert_almost_eq(player.global_position.x, 0.0, 0.01)
	assert_almost_eq(player.velocity.z, -_settings.walk_speed, 0.01)


func test_sprints_forward_but_not_backward() -> void:
	var player: Player = await _spawn_grounded_player()
	Input.action_press(&"sprint")
	Input.action_press(&"move_forward")
	await wait_physics_frames(30)
	assert_almost_eq(player.velocity.z, -_settings.sprint_speed, 0.01)
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	await wait_physics_frames(30)
	assert_almost_eq(player.velocity.z, _settings.walk_speed, 0.01)


func test_movement_follows_facing() -> void:
	var player: Player = await _spawn_grounded_player()
	player.apply_look(Vector2(PI / 2.0, 0.0))
	Input.action_press(&"move_forward")
	await wait_physics_frames(30)
	assert_gt(player.global_position.x, 1.0, "turning right then walking moves along +X")
	assert_almost_eq(player.global_position.z, 0.0, 0.01)


func test_stops_when_input_released() -> void:
	var player: Player = await _spawn_grounded_player()
	Input.action_press(&"move_forward")
	await wait_physics_frames(20)
	Input.action_release(&"move_forward")
	await wait_physics_frames(20)
	assert_eq(player.velocity, Vector3.ZERO)


func test_jump_leaves_floor_and_lands_again() -> void:
	var player: Player = await _spawn_grounded_player()
	Input.action_press(&"jump")
	await wait_physics_frames(10)
	assert_false(player.is_on_floor())
	assert_gt(player.global_position.y, 0.5)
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
	motion.relative = Vector2(100.0, 0.0)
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


func test_released_mouse_stops_look_and_fire_until_recaptured() -> void:
	var player: Player = await _spawn_grounded_player()
	var weapon: Weapon = _weapon_of(player)
	var full: int = weapon.data.magazine_size
	_send_key_action(player, &"ui_cancel")

	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(100.0, 0.0)
	player.get_node("PlayerInput")._unhandled_input(motion)
	Input.action_press(&"fire")
	await wait_physics_frames(10)
	assert_eq(player.rotation.y, 0.0, "mouse movement is ignored while released")
	assert_eq(weapon.ammo_in_magazine, full, "fire is ignored while released")

	_click(player)
	await wait_physics_frames(10)
	assert_eq(weapon.ammo_in_magazine, full, "the click that recaptures does not fire")

	Input.action_release(&"fire")
	await wait_physics_frames(2)
	Input.action_press(&"fire")
	await wait_physics_frames(3)
	assert_lt(weapon.ammo_in_magazine, full, "the next press fires")
