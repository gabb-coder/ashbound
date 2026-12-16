extends GutTest
## Walks the real player around the greybox sandbox.

const SANDBOX_SCENE: PackedScene = preload("res://src/world/sandbox.tscn")
const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const SETTLE_FRAMES: int = 10
const RAMP_FOOT: Vector3 = Vector3(8.0, 0.1, -5.0)
const BEFORE_LOW_STEP: Vector3 = Vector3(-6.0, 0.1, -5.0)
const LOW_STEP_HEIGHT: float = 0.5
const AIRBORNE_FRAMES: int = 30
const LANDING_FRAMES: int = 40
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
const BODY_HEIGHT: float = 0.7
const HEAD_HEIGHT: float = 1.6

var _player: Player


func before_each() -> void:
	WorldOrigin.reset()
	add_child_autofree(SANDBOX_SCENE.instantiate())
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)


func after_each() -> void:
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	Input.action_release(&"fire")
	Combat.forget_peer(NetManager.HOST_PEER_ID)
	WorldOrigin.reset()


func _place_player(position: Vector3) -> void:
	_player.global_position = position
	await wait_physics_frames(SETTLE_FRAMES)


func _aim_player_at(point: Vector3) -> void:
	var eye: Vector3 = _player.get_node("Head/Camera3D").global_position
	var to_point: Vector3 = point - eye
	var yaw: float = atan2(to_point.x, -to_point.z)
	var pitch: float = atan2(to_point.y, Vector2(to_point.x, to_point.z).length())
	_player.apply_look(Vector2(yaw, -pitch))


func _fire_for(frames: int) -> void:
	Input.action_press(&"fire")
	await wait_physics_frames(frames)
	Input.action_release(&"fire")
	await wait_physics_frames(2)


func _dummy_health(dummy_name: String) -> float:
	var damageable: Damageable = get_tree().root.find_child(dummy_name, true, false).get_node(
		"Damageable"
	)
	return damageable.health


func _dummy_point(dummy_name: String, height: float) -> Vector3:
	var dummy: Node3D = get_tree().root.find_child(dummy_name, true, false)
	return dummy.global_position + Vector3(0.0, height, 0.0)


func test_shooting_a_dummy_in_the_body_damages_it() -> void:
	watch_signals(EventBus)
	await _place_player(Vector3(0.0, 0.1, 0.0))
	_aim_player_at(_dummy_point("DummyNear", BODY_HEIGHT))
	await _fire_for(2)
	assert_eq(_dummy_health("DummyNear"), 100.0 - RIFLE.damage)
	assert_signal_emitted(EventBus, "damage_dealt")


func test_headshot_does_double_damage() -> void:
	await _place_player(Vector3(0.0, 0.1, 0.0))
	_aim_player_at(_dummy_point("DummyNear", HEAD_HEIGHT))
	await _fire_for(2)
	assert_eq(_dummy_health("DummyNear"), 100.0 - RIFLE.damage * 2.0)


func test_sustained_fire_kills_the_dummy() -> void:
	watch_signals(EventBus)
	await _place_player(Vector3(0.0, 0.1, 0.0))
	_aim_player_at(_dummy_point("DummyNear", BODY_HEIGHT))
	await _fire_for(45)
	assert_eq(_dummy_health("DummyNear"), 0.0)
	assert_signal_emit_count(EventBus, "enemy_killed", 1)


func test_wall_protects_the_dummy_behind_it() -> void:
	await _place_player(Vector3(-4.0, 0.1, -15.0))
	_aim_player_at(_dummy_point("DummyBehindWall", BODY_HEIGHT))
	await _fire_for(10)
	assert_eq(_dummy_health("DummyBehindWall"), 100.0)


func test_dummy_blocks_the_player() -> void:
	await _place_player(Vector3(0.0, 0.1, -7.0))
	Input.action_press(&"move_forward")
	await wait_physics_frames(90)
	assert_gt(_player.global_position.z, -10.0, "stopped in front of the dummy at z = -10")


func test_player_stands_on_ground() -> void:
	await _place_player(Vector3(0.0, 0.1, 0.0))
	assert_true(_player.is_on_floor())
	assert_almost_eq(_player.global_position.y, 0.0, 0.05)


func test_player_walks_up_ramp() -> void:
	await _place_player(RAMP_FOOT)
	Input.action_press(&"move_forward")
	await wait_physics_frames(120)
	assert_gt(_player.global_position.y, 1.0, "climbed the ramp")
	assert_true(_player.is_on_floor())


func test_low_step_blocks_walking_but_not_jumping() -> void:
	await _place_player(BEFORE_LOW_STEP)
	Input.action_press(&"move_forward")
	await wait_physics_frames(60)
	assert_almost_eq(_player.global_position.y, 0.0, 0.05, "walking alone does not climb it")

	Input.action_press(&"jump")
	await wait_physics_frames(AIRBORNE_FRAMES)
	Input.action_release(&"move_forward")
	await wait_physics_frames(LANDING_FRAMES)
	assert_almost_eq(_player.global_position.y, LOW_STEP_HEIGHT, 0.05)
	assert_true(_player.is_on_floor())
