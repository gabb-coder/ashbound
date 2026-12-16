extends GutTest
## Climbing over ledges: the motion plan on its own, the motor's handling of
## it, and the ledge probe against real colliders.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const DELTA: float = 1.0 / 60.0
const TOLERANCE: float = 0.001
const FORWARD: Vector3 = Vector3.FORWARD
const LEDGE: float = 1.0
const FLOOR_SIZE: Vector3 = Vector3(40.0, 1.0, 40.0)
const BLOCK_DEPTH: float = 3.0
## Front face of the test block. The player spawns at the origin facing it.
const BLOCK_FACE_Z: float = -0.9
const SETTLE_FRAMES: int = 10

var _settings: PlayerMovementSettings


func before_each() -> void:
	WorldOrigin.reset()
	_settings = PlayerMovementSettings.new()


func after_each() -> void:
	for action: StringName in [&"move_forward", &"jump", &"crouch"]:
		Input.action_release(action)
	WorldOrigin.reset()


## Runs a vault to its end with nothing in the way. Returns how the body
## moved: x is distance forward, y is height gained, z is the peak height.
func _run_vault(vault: VaultMove, start: Vector3) -> Vector3:
	var velocity: Vector3 = start
	var position: Vector3 = Vector3.ZERO
	var peak: float = 0.0
	for _step: int in 600:
		if vault.is_done():
			break
		var next: Vector3 = vault.step(velocity, DELTA)
		assert_lte(
			(next - velocity).length(),
			_settings.vault_acceleration * DELTA * sqrt(2.0) + TOLERANCE,
			"velocity never jumps",
		)
		velocity = next
		position += velocity * DELTA
		peak = maxf(peak, position.y)
	return Vector3(-position.z, position.y, peak)


func test_plan_rises_to_the_ledge_without_overshooting() -> void:
	var moved: Vector3 = _run_vault(VaultMove.new(_settings, LEDGE, FORWARD), Vector3.ZERO)
	assert_almost_eq(moved.y, LEDGE + _settings.vault_clearance, 0.02, "ends just clear of it")
	assert_almost_eq(moved.z, moved.y, 0.01, "no bounce over the top")
	assert_almost_eq(moved.x, _settings.vault_forward_distance, 0.05)


func test_plan_does_not_move_forward_until_the_feet_clear_the_ledge() -> void:
	var vault: VaultMove = VaultMove.new(_settings, LEDGE, FORWARD)
	var velocity: Vector3 = Vector3.ZERO
	var height: float = 0.0
	for _step: int in 600:
		velocity = vault.step(velocity, DELTA)
		height += velocity.y * DELTA
		if velocity.z < 0.0:
			break
	assert_gte(height, LEDGE - TOLERANCE)


func test_plan_sheds_the_run_up_instead_of_keeping_it() -> void:
	var vault: VaultMove = VaultMove.new(_settings, LEDGE, FORWARD)
	var velocity: Vector3 = FORWARD * _settings.sprint_speed
	velocity = vault.step(velocity, DELTA)
	var expected: float = _settings.sprint_speed - _settings.vault_acceleration * DELTA
	assert_almost_eq(-velocity.z, expected, TOLERANCE)


func test_plan_gives_up_when_it_takes_too_long() -> void:
	var vault: VaultMove = VaultMove.new(_settings, LEDGE, FORWARD)
	for _step: int in ceili(_settings.vault_max_seconds / DELTA) + 1:
		# A blocked body: the plan keeps asking, nothing moves.
		vault.step(Vector3.ZERO, DELTA)
	assert_true(vault.is_done())


func test_motor_ignores_input_while_vaulting_and_hands_back_control() -> void:
	var motor: PlayerMotor = PlayerMotor.new(_settings)
	var input: MotorInput = MotorInput.new()
	input.wish_direction = Vector3.BACK
	input.wants_crouch = true
	motor.begin_vault(LEDGE, FORWARD)
	var velocity: Vector3 = motor.step(Vector3.ZERO, input, DELTA)
	assert_true(motor.is_vaulting())
	assert_eq(motor.state.stance, PlayerStance.Kind.VAULT)
	assert_gt(velocity.y, 0.0, "climbing, not walking backwards")
	assert_eq(velocity.z, 0.0)
	assert_false(motor.state.on_floor)
	var stride: float = motor.state.stride_phase
	input.on_floor = false
	for _step: int in 600:
		if not motor.is_vaulting():
			break
		velocity = motor.step(velocity, input, DELTA)
	assert_false(motor.is_vaulting())
	assert_eq(motor.state.stride_phase, stride, "no footsteps during a vault")
	assert_ne(motor.stance.kind, PlayerStance.Kind.VAULT)


func _add_box(size: Vector3, at: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child_autofree(body)


## A block `height` tall whose front face is BLOCK_FACE_Z, on a floor.
func _add_floor_and_block(height: float) -> void:
	_add_box(FLOOR_SIZE, Vector3(0.0, -FLOOR_SIZE.y / 2.0, 0.0))
	_add_box(
		Vector3(BLOCK_DEPTH, height, BLOCK_DEPTH),
		Vector3(0.0, height / 2.0, BLOCK_FACE_Z - BLOCK_DEPTH / 2.0),
	)


func _spawn_player() -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	add_child_autofree(player)
	await wait_physics_frames(SETTLE_FRAMES)
	return player


func _find_ledge(player: Player) -> float:
	var collider: CollisionShape3D = player.get_node("CollisionShape3D")
	var probe: VaultProbe = VaultProbe.new(_settings)
	return probe.find_ledge(player, FORWARD, collider.shape)


func test_probe_measures_a_ledge_in_reach() -> void:
	_add_floor_and_block(LEDGE)
	var player: Player = await _spawn_player()
	assert_almost_eq(_find_ledge(player), LEDGE, 0.02)


func test_probe_ignores_ledges_outside_the_height_limits() -> void:
	_add_floor_and_block(_settings.vault_max_height + 0.3)
	var player: Player = await _spawn_player()
	assert_eq(_find_ledge(player), VaultProbe.NONE, "too tall")


func test_probe_ignores_low_obstacles() -> void:
	_add_floor_and_block(_settings.vault_min_height - 0.2)
	var player: Player = await _spawn_player()
	assert_eq(_find_ledge(player), VaultProbe.NONE, "low enough to step or jump")


func test_probe_ignores_ledges_out_of_reach() -> void:
	_add_floor_and_block(LEDGE)
	var player: Player = await _spawn_player()
	player.global_position.z = 2.0
	await wait_physics_frames(2)
	assert_eq(_find_ledge(player), VaultProbe.NONE)


func test_probe_needs_room_to_stand_on_top() -> void:
	_add_floor_and_block(LEDGE)
	# A slab over the block, too low to stand under.
	_add_box(
		Vector3(BLOCK_DEPTH, 0.4, BLOCK_DEPTH),
		Vector3(0.0, LEDGE + 1.2, BLOCK_FACE_Z - BLOCK_DEPTH / 2.0),
	)
	var player: Player = await _spawn_player()
	assert_eq(_find_ledge(player), VaultProbe.NONE)


func test_probe_needs_headroom_to_climb() -> void:
	_add_floor_and_block(LEDGE)
	# A slab right over the player's head.
	_add_box(Vector3(2.0, 0.4, 1.6), Vector3(0.0, _settings.stand_height + 0.3, 0.0))
	var player: Player = await _spawn_player()
	assert_eq(_find_ledge(player), VaultProbe.NONE)


func test_jump_at_a_ledge_climbs_onto_it() -> void:
	_add_floor_and_block(LEDGE)
	var player: Player = await _spawn_player()
	Input.action_press(&"move_forward")
	await wait_physics_frames(2)
	Input.action_press(&"jump")
	var vaulted: bool = false
	for _frame: int in 240:
		await wait_physics_frames(1)
		vaulted = vaulted or player.get_movement_state().stance == PlayerStance.Kind.VAULT
		if vaulted and player.is_grounded():
			break
	assert_true(vaulted)
	assert_almost_eq(player.global_position.y, LEDGE, 0.02, "standing on the block")
	assert_lt(player.global_position.z, BLOCK_FACE_Z, "over its edge")


func test_jump_without_moving_forward_is_just_a_jump() -> void:
	_add_floor_and_block(LEDGE)
	var player: Player = await _spawn_player()
	Input.action_press(&"jump")
	await wait_physics_frames(4)
	assert_ne(player.get_movement_state().stance, PlayerStance.Kind.VAULT)
	assert_false(player.is_grounded(), "left the ground")
	await wait_physics_frames(90)
	assert_almost_eq(player.global_position.y, 0.0, 0.02, "came back down where it was")


func test_cannot_vault_while_crouched() -> void:
	_add_floor_and_block(LEDGE)
	var player: Player = await _spawn_player()
	Input.action_press(&"crouch")
	await wait_physics_frames(40)
	Input.action_press(&"move_forward")
	Input.action_press(&"jump")
	await wait_physics_frames(6)
	assert_ne(player.get_movement_state().stance, PlayerStance.Kind.VAULT)
