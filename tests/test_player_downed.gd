extends GutTest
## A downed or dead player on the real player scene: what input still does,
## how the body goes down, crawls and is moved, with physics running.
## PlayerVitalsLink sets the condition in the game; here the test does.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const FLOOR_SIZE: Vector3 = Vector3(200.0, 1.0, 200.0)
const SETTLE_FRAMES: int = 10
const TICKS_PER_SECOND: int = 60
const TOLERANCE: float = 0.001
## The capsule's radius in player.tscn, m.
const STANDING_RADIUS: float = 0.4
const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right", &"jump", &"sprint",
	&"fire", &"reload", &"crouch", &"aim", &"interact",
]

var _settings: PlayerMovementSettings


func before_each() -> void:
	WorldOrigin.reset()
	_settings = load("res://src/player/default_movement_settings.tres")
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = FLOOR_SIZE
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0.0, -FLOOR_SIZE.y / 2.0, 0.0)
	add_child_autofree(body)


func after_each() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)
	WorldOrigin.reset()


func _spawn_grounded_player() -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	add_child_autofree(player)
	await wait_physics_frames(SETTLE_FRAMES)
	return player


func _input_of(player: Player) -> PlayerInput:
	return player.get_node("PlayerInput")


func _weapon_of(player: Player) -> Weapon:
	return player.get_node("Head/Camera3D/Weapon")


func _collider_height(player: Player) -> float:
	var collider: CollisionShape3D = player.get_node("CollisionShape3D")
	var capsule: CapsuleShape3D = collider.shape
	return capsule.height


func _eye_height(player: Player) -> float:
	return player.get_eye_position().y - player.global_position.y


## What PlayerVitalsLink does when the host reports `condition`.
func _set_condition(player: Player, condition: PlayerCondition.Kind) -> void:
	_input_of(player).condition = condition
	player._locomotion.set_downed(condition != PlayerCondition.Kind.ALIVE)


func test_downed_player_crawls_but_cannot_fire_aim_sprint_jump_or_reload() -> void:
	var player: Player = await _spawn_grounded_player()
	var weapon: Weapon = _weapon_of(player)
	# A part-used magazine, so a reload that got through would start.
	weapon.ammo_in_magazine -= 1
	var full: int = weapon.ammo_in_magazine
	_set_condition(player, PlayerCondition.Kind.DOWNED)
	for action: StringName in [&"move_forward", &"sprint", &"fire", &"aim", &"jump", &"reload"]:
		Input.action_press(action)
	var highest: float = 0.0
	for _frame: int in TICKS_PER_SECOND:
		await wait_physics_frames(1)
		highest = maxf(highest, player.global_position.y)
	assert_eq(weapon.ammo_in_magazine, full, "fire is ignored")
	assert_false(weapon.is_reloading(), "reload is ignored")
	assert_eq(weapon.get_aim_amount(), 0.0, "aim is ignored")
	assert_almost_eq(highest, 0.0, 0.01, "jump is ignored")
	assert_eq(player.get_movement_state().stance, PlayerStance.Kind.DOWNED, "no sprint")
	assert_lt(player.global_position.z, -0.1, "but it drags itself forward")


func test_gravity_still_pulls_a_downed_body() -> void:
	var player: Player = await _spawn_grounded_player()
	_set_condition(player, PlayerCondition.Kind.DOWNED)
	player.global_position = Vector3(0.0, 3.0, 0.0)
	await wait_physics_frames(SETTLE_FRAMES)
	assert_lt(player.global_position.y, 3.0, "the body falls")
	await wait_physics_frames(TICKS_PER_SECOND)
	assert_almost_eq(player.global_position.y, 0.0, 0.05, "and lands")


func test_collider_and_eyes_go_down_together_over_downed_seconds() -> void:
	var player: Player = await _spawn_grounded_player()
	var heights: Array[float] = [_collider_height(player)]
	var eyes: Array[float] = [_eye_height(player)]
	_set_condition(player, PlayerCondition.Kind.DOWNED)
	var ticks: int = roundi(_settings.downed_seconds * TICKS_PER_SECOND)
	# One sample per physics tick, whatever GUT's frame waits count.
	for _tick: int in ticks + 10:
		await get_tree().physics_frame
		heights.append(_collider_height(player))
		eyes.append(_eye_height(player))
	for index: int in range(1, heights.size()):
		assert_true(heights[index] <= heights[index - 1] + TOLERANCE, "never rises")
		assert_true(eyes[index] <= eyes[index - 1] + TOLERANCE, "never rises")
	var height_start: int = _first_index(heights, func(h: float) -> bool: return h < heights[0])
	var eye_start: int = _first_index(eyes, func(e: float) -> bool: return e < eyes[0])
	var height_end: int = _first_index(
		heights, func(h: float) -> bool: return h <= _settings.downed_height + TOLERANCE
	)
	var eye_end: int = _first_index(
		eyes, func(e: float) -> bool: return e <= _settings.downed_eye_height + TOLERANCE
	)
	assert_eq(eye_start, height_start, "they start on the same tick")
	assert_between(eye_end, height_end - 1, height_end + 1, "and settle together")
	assert_between(height_end - height_start, ticks - 3, ticks + 1, "over downed_seconds")
	assert_almost_eq(heights[-1], _settings.downed_height, TOLERANCE)
	assert_almost_eq(eyes[-1], _settings.downed_eye_height, TOLERANCE)


func _first_index(values: Array[float], test: Callable) -> int:
	for index: int in values.size():
		if test.call(values[index]):
			return index
	return -1


func test_a_crawl_is_never_faster_than_crawl_speed() -> void:
	var player: Player = await _spawn_grounded_player()
	_set_condition(player, PlayerCondition.Kind.DOWNED)
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await wait_physics_frames(TICKS_PER_SECOND / 2)
	var fastest: float = 0.0
	for _frame: int in TICKS_PER_SECOND * 2:
		await wait_physics_frames(1)
		fastest = maxf(fastest, Vector2(player.velocity.x, player.velocity.z).length())
	assert_lt(fastest, _settings.crawl_speed + TOLERANCE)
	assert_almost_eq(fastest, _settings.crawl_speed, 0.01, "and does reach it")


func test_dead_player_can_only_look() -> void:
	var player: Player = await _spawn_grounded_player()
	var input: PlayerInput = _input_of(player)
	_set_condition(player, PlayerCondition.Kind.DEAD)
	Input.action_press(&"move_forward")
	await wait_physics_frames(SETTLE_FRAMES)
	assert_eq(input.get_move_vector(), Vector2.ZERO)
	assert_almost_eq(player.global_position.z, 0.0, TOLERANCE, "no crawling")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.screen_relative = Vector2(100.0, 0.0)
	input._unhandled_input(motion)
	await wait_process_frames(2)
	assert_almost_eq(player.rotation.y, -100.0 * input.mouse_sensitivity, 0.0001, "looks")


func test_interact_is_held_only_by_a_player_who_is_up() -> void:
	var player: Player = await _spawn_grounded_player()
	var input: PlayerInput = _input_of(player)
	Input.action_press(&"interact")
	assert_true(input.interact_held())
	input.condition = PlayerCondition.Kind.DOWNED
	assert_false(input.interact_held())
	input.condition = PlayerCondition.Kind.DEAD
	assert_false(input.interact_held())
	GameState.menu_open = true
	input.condition = PlayerCondition.Kind.ALIVE
	assert_false(input.interact_held(), "not behind the menu")
	GameState.menu_open = false


func test_getting_up_brings_back_height_and_the_jump() -> void:
	var player: Player = await _spawn_grounded_player()
	_set_condition(player, PlayerCondition.Kind.DOWNED)
	await wait_physics_frames(TICKS_PER_SECOND)
	_set_condition(player, PlayerCondition.Kind.ALIVE)
	await wait_physics_frames(TICKS_PER_SECOND)
	assert_almost_eq(_collider_height(player), _settings.stand_height, TOLERANCE)
	assert_almost_eq(_eye_height(player), _settings.stand_eye_height, TOLERANCE)
	var capsule: CapsuleShape3D = (player.get_node("CollisionShape3D") as CollisionShape3D).shape
	assert_almost_eq(capsule.radius, STANDING_RADIUS, TOLERANCE, "as wide as before")
	Input.action_press(&"jump")
	await wait_physics_frames(10)
	assert_gt(player.global_position.y, 0.1, "jumps again")


func test_teleport_puts_the_body_at_rest_and_forgets_the_old_ground() -> void:
	var player: Player = await _spawn_grounded_player()
	Input.action_press(&"move_forward")
	await wait_physics_frames(30)
	assert_true(player._locomotion.is_grounded())
	var target: Vector3 = Vector3(20.0, 2.0, 10.0)
	player._locomotion.teleport(target)
	assert_eq(player.global_position, target)
	assert_eq(player.velocity, Vector3.ZERO)
	assert_false(player._locomotion.is_grounded(), "the ground it left is forgotten")
	Input.action_release(&"move_forward")
	await wait_physics_frames(TICKS_PER_SECOND)
	assert_true(player._locomotion.is_grounded(), "it finds the ground under it")
	assert_almost_eq(player.global_position.y, 0.0, 0.05)


func test_speed_scale_slows_the_walk_through_the_motor() -> void:
	var player: Player = await _spawn_grounded_player()
	player._locomotion.speed_scale = 0.5
	Input.action_press(&"move_forward")
	await wait_physics_frames(TICKS_PER_SECOND)
	assert_almost_eq(player.velocity.length(), _settings.walk_speed * 0.5, 0.01)
	player._locomotion.speed_scale = 1.0
	await wait_physics_frames(1)
	assert_lt(player.velocity.length(), _settings.walk_speed - 0.5, "speeds up, no jump")
	await wait_physics_frames(TICKS_PER_SECOND)
	assert_almost_eq(player.velocity.length(), _settings.walk_speed, 0.01)
