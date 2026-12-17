extends GutTest
## Walks the real player around the greybox sandbox.

const SANDBOX_SCENE: PackedScene = preload("res://src/world/sandbox.tscn")
const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const SETTLE_FRAMES: int = 10
const RAMP_FOOT: Vector3 = Vector3(8.0, 0.1, -5.0)
const BEFORE_LOW_STEP: Vector3 = Vector3(-6.0, 0.1, -5.0)
const LOW_STEP_HEIGHT: float = 0.5
## Close enough to the low step's face (z = -6.5) to climb it.
const LOW_STEP_REACH: float = -5.8
const BEFORE_CURB: Vector3 = Vector3(-3.0, 0.1, -5.0)
const ON_CURB: Vector3 = Vector3(-3.0, 0.35, -7.0)
const CURB_HEIGHT: float = 0.25
const WALK_SPEED: float = 4.0
const SOFT_LANDING_SPEED: float = 2.5
const RAMP_TOP: Vector3 = Vector3(8.0, 2.5, -16.0)
## Where a body walking towards -Z first touches the curb.
const CURB_FACE: float = -6.0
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
	Input.action_release(&"aim")
	Combat.forget_peer(NetManager.HOST_PEER_ID)
	WorldOrigin.reset()


func _place_player(position: Vector3) -> void:
	_player.global_position = position
	await wait_physics_frames(SETTLE_FRAMES)


func _aim_player_at(point: Vector3) -> void:
	var eye: Vector3 = _player.get_eye_position()
	var to_point: Vector3 = point - eye
	var yaw: float = atan2(to_point.x, -to_point.z)
	var pitch: float = atan2(to_point.y, Vector2(to_point.x, to_point.z).length())
	_player.apply_look(Vector2(yaw, -pitch))


## Brings the sights up to the eye, where the rifle shoots straight.
func _raise_sights() -> void:
	Input.action_press(&"aim")
	await wait_physics_frames(ceili(RIFLE.aim_seconds * 60.0) + 2)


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
	await _raise_sights()
	await _fire_for(2)
	assert_eq(_dummy_health("DummyNear"), 100.0 - RIFLE.damage)
	assert_signal_emitted(EventBus, "damage_dealt")


func test_headshot_does_double_damage() -> void:
	await _place_player(Vector3(0.0, 0.1, 0.0))
	_aim_player_at(_dummy_point("DummyNear", HEAD_HEIGHT))
	await _raise_sights()
	await _fire_for(2)
	assert_eq(_dummy_health("DummyNear"), 100.0 - RIFLE.damage * 2.0)


func test_sustained_fire_kills_the_dummy() -> void:
	watch_signals(EventBus)
	await _place_player(Vector3(0.0, 0.1, 0.0))
	_aim_player_at(_dummy_point("DummyNear", BODY_HEIGHT))
	await _raise_sights()
	await _fire_for(45)
	assert_eq(_dummy_health("DummyNear"), 0.0)
	assert_signal_emit_count(EventBus, "enemy_killed", 1)


func test_wall_protects_the_dummy_behind_it() -> void:
	await _place_player(Vector3(-4.0, 0.1, -15.0))
	_aim_player_at(_dummy_point("DummyBehindWall", BODY_HEIGHT))
	await _raise_sights()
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
	await wait_physics_frames(60)
	var flat_speed: float = _player.velocity.length()
	await wait_physics_frames(120)
	assert_gt(_player.global_position.y, 1.0, "climbed the ramp")
	assert_true(_player.is_grounded())
	assert_lt(_player.get_real_velocity().length(), flat_speed - 0.5, "uphill is slower")


func test_walks_over_a_curb_without_losing_pace() -> void:
	await _place_player(BEFORE_CURB)
	Input.action_press(&"move_forward")
	var slowest: float = WALK_SPEED
	for _frame: int in 120:
		await wait_physics_frames(1)
		if _player.global_position.z < ON_CURB.z:
			break
		if _player.global_position.z < CURB_FACE:
			slowest = minf(slowest, _player.velocity.length())
	assert_almost_eq(_player.global_position.y, CURB_HEIGHT, 0.02, "stepped up onto it")
	assert_true(_player.is_grounded())
	assert_gt(slowest, WALK_SPEED * 0.75, "never stopped against it")
	assert_almost_eq(_player.velocity.length(), WALK_SPEED, 0.05, "the curb did not stop it")


func test_stepping_off_a_curb_is_a_short_soft_drop() -> void:
	await _place_player(ON_CURB)
	_player.apply_look(Vector2(PI, 0.0))
	Input.action_press(&"move_forward")
	var airborne_frames: int = 0
	var hardest_landing: float = 0.0
	for _frame: int in 90:
		await wait_physics_frames(1)
		airborne_frames += 0 if _player.is_grounded() else 1
		hardest_landing = maxf(hardest_landing, _player.get_movement_state().landing_speed)
	assert_almost_eq(_player.global_position.y, 0.0, 0.02, "back on the ground")
	assert_lt(airborne_frames, 20, "a short drop")
	assert_lt(hardest_landing, SOFT_LANDING_SPEED, "too gentle to cost speed")
	assert_almost_eq(_player.velocity.length(), WALK_SPEED, 0.05)


func test_walks_down_the_ramp_without_leaving_it() -> void:
	await _place_player(RAMP_TOP)
	_player.apply_look(Vector2(PI, 0.0))
	Input.action_press(&"move_forward")
	var airborne_frames: int = 0
	var fastest: float = 0.0
	for _frame: int in 120:
		await wait_physics_frames(1)
		if _player.global_position.y > 0.3:
			airborne_frames += 0 if _player.is_grounded() else 1
			fastest = maxf(fastest, _player.velocity.length())
	assert_eq(airborne_frames, 0, "feet stayed on the slope")
	assert_gt(fastest, WALK_SPEED + 0.1, "downhill is a little faster")
	assert_lt(_player.global_position.y, 1.0, "came down")


func test_vaults_the_low_step_from_a_walk() -> void:
	await _place_player(BEFORE_LOW_STEP)
	Input.action_press(&"move_forward")
	for _frame: int in 120:
		await wait_physics_frames(1)
		if _player.global_position.z < LOW_STEP_REACH:
			break
	Input.action_press(&"jump")
	var vaulted: bool = false
	for _frame: int in 120:
		await wait_physics_frames(1)
		vaulted = vaulted or _player.get_movement_state().stance == PlayerStance.Kind.VAULT
		if vaulted and _player.is_grounded():
			break
	assert_true(vaulted)
	assert_almost_eq(_player.global_position.y, LOW_STEP_HEIGHT, 0.02, "on top of the step")


func test_low_step_is_too_tall_to_walk_over() -> void:
	await _place_player(BEFORE_LOW_STEP)
	Input.action_press(&"move_forward")
	var lowest: float = 0.0
	var highest: float = 0.0
	for _frame: int in 90:
		await wait_physics_frames(1)
		lowest = minf(lowest, _player.global_position.y)
		highest = maxf(highest, _player.global_position.y)
	assert_gt(_player.global_position.z, -6.5, "stopped at its face")
	assert_lt(highest, 0.01, "walking alone does not climb it")
	assert_gt(lowest, -0.01, "and pushing against it does not sink into the ground")


func test_the_arch_and_the_wall_have_their_own_reverb_and_the_field_has_none() -> void:
	var tree: SceneTree = get_tree()
	var under_arch: ReverbZone = ReverbZone.find_at(tree, Vector3(0.0, 1.6, -72.0))
	var behind_wall: ReverbZone = ReverbZone.find_at(tree, Vector3(-4.0, 1.6, -28.0))
	assert_not_null(under_arch)
	assert_eq(under_arch.name, &"UnderArch")
	assert_not_null(behind_wall)
	assert_eq(behind_wall.name, &"BehindWall")
	assert_null(ReverbZone.find_at(tree, Vector3(0.0, 1.6, 0.0)), "open ground")
	assert_gt(under_arch.reverb.wet, behind_wall.reverb.wet, "stone overhead rings more")


func test_every_surface_a_player_can_walk_on_has_a_footstep() -> void:
	var foley: PlayerFoley = _player.get_node("Foley")
	for place: Vector3 in [Vector3(0.0, 0.1, 0.0), RAMP_FOOT + Vector3(0.0, 0.5, -4.0), ON_CURB]:
		_place_player(place)
		await wait_physics_frames(SETTLE_FRAMES)
		var surface: SurfaceMaterial = foley.surface_under(_player)
		assert_not_null(surface, "a surface at %s" % place)
		if surface != null:
			assert_not_null(surface.footstep_sound, "%s can be walked on" % surface.id)
