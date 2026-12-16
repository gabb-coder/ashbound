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

var _player: Player


func before_each() -> void:
	WorldOrigin.reset()
	add_child_autofree(SANDBOX_SCENE.instantiate())
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)


func after_each() -> void:
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	WorldOrigin.reset()


func _place_player(position: Vector3) -> void:
	_player.global_position = position
	await wait_physics_frames(SETTLE_FRAMES)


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
