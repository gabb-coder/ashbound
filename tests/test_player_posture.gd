extends GutTest
## Crouching with the real player scene: collider, eyes and headroom.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const FLOOR_SIZE: Vector3 = Vector3(60.0, 1.0, 60.0)
const BEAM_SIZE: Vector3 = Vector3(6.0, 0.4, 3.0)
## Underside of the beam: too low to stand under, high enough to crouch under.
const BEAM_UNDERSIDE: float = 1.4
const BEAM_Z: float = -4.0
const REMOTE_PEER_ID: int = 2
const SETTLE_FRAMES: int = 10
const CROUCH_FRAMES: int = 40
const TOLERANCE: float = 0.01

var _settings: PlayerMovementSettings


func before_each() -> void:
	WorldOrigin.reset()
	_settings = load("res://src/player/default_movement_settings.tres")
	_add_box(FLOOR_SIZE, Vector3(0.0, -FLOOR_SIZE.y / 2.0, 0.0))


func after_each() -> void:
	for action: StringName in [&"crouch", &"move_forward", &"move_back", &"jump"]:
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


func _add_beam() -> void:
	_add_box(BEAM_SIZE, Vector3(0.0, BEAM_UNDERSIDE + BEAM_SIZE.y / 2.0, BEAM_Z))


func _spawn_player(authority: int = NetManager.HOST_PEER_ID) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.set_multiplayer_authority(authority)
	add_child_autofree(player)
	await wait_physics_frames(SETTLE_FRAMES)
	return player


func _capsule_of(player: Player) -> CapsuleShape3D:
	var collider: CollisionShape3D = player.get_node("CollisionShape3D")
	return collider.shape


func test_standing_matches_the_settings() -> void:
	var player: Player = await _spawn_player()
	assert_almost_eq(_capsule_of(player).height, _settings.stand_height, TOLERANCE)
	assert_almost_eq(player.get_eye_position().y, _settings.stand_eye_height, TOLERANCE)


func test_crouching_lowers_collider_and_eyes_together_with_feet_planted() -> void:
	var player: Player = await _spawn_player()
	Input.action_press(&"crouch")
	await wait_physics_frames(3)
	var part_way: float = _capsule_of(player).height
	assert_between(part_way, _settings.crouch_height + 0.05, _settings.stand_height - 0.001)
	await wait_physics_frames(CROUCH_FRAMES)
	assert_almost_eq(_capsule_of(player).height, _settings.crouch_height, TOLERANCE)
	assert_almost_eq(player.get_eye_position().y, _settings.crouch_eye_height, TOLERANCE)
	var head: Node3D = player.get_node("Head")
	assert_almost_eq(head.global_position.y, _settings.crouch_eye_height, TOLERANCE)
	assert_almost_eq(player.global_position.y, 0.0, TOLERANCE, "feet did not move")
	assert_true(player.is_grounded())
	assert_eq(player.get_movement_state().stance, PlayerStance.Kind.CROUCH)


func test_cannot_walk_under_a_low_beam_standing() -> void:
	_add_beam()
	var player: Player = await _spawn_player()
	Input.action_press(&"move_forward")
	await wait_physics_frames(120)
	assert_gt(player.global_position.z, BEAM_Z + BEAM_SIZE.z / 2.0, "stopped at the beam")


func test_crouch_walks_under_a_low_beam_and_cannot_stand_there() -> void:
	_add_beam()
	var player: Player = await _spawn_player()
	Input.action_press(&"crouch")
	Input.action_press(&"move_forward")
	for _frame: int in 300:
		await wait_physics_frames(1)
		if player.global_position.z < BEAM_Z:
			break
	assert_lt(player.global_position.z, BEAM_Z + 0.1, "got under the beam")

	Input.action_release(&"move_forward")
	Input.action_release(&"crouch")
	await wait_physics_frames(CROUCH_FRAMES)
	assert_almost_eq(_capsule_of(player).height, _settings.crouch_height, TOLERANCE)
	assert_eq(player.get_movement_state().stance, PlayerStance.Kind.CROUCH, "no room to stand")
	Input.action_press(&"jump")
	await wait_physics_frames(5)
	assert_true(player.is_grounded(), "and no room to jump")
	Input.action_release(&"jump")

	Input.action_press(&"move_back")
	for _frame: int in 300:
		await wait_physics_frames(1)
		if player.get_movement_state().stance == PlayerStance.Kind.STAND:
			break
	Input.action_release(&"move_back")
	await wait_physics_frames(CROUCH_FRAMES)
	assert_almost_eq(_capsule_of(player).height, _settings.stand_height, TOLERANCE)
	assert_gt(player.global_position.z, BEAM_Z + BEAM_SIZE.z / 2.0, "stood up once clear")


func test_each_player_has_its_own_collider() -> void:
	var local: Player = await _spawn_player()
	var remote: Player = await _spawn_player(REMOTE_PEER_ID)
	Input.action_press(&"crouch")
	await wait_physics_frames(CROUCH_FRAMES)
	assert_almost_eq(_capsule_of(local).height, _settings.crouch_height, TOLERANCE)
	assert_almost_eq(_capsule_of(remote).height, _settings.stand_height, TOLERANCE)
