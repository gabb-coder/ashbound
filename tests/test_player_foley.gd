extends GutTest
## Runs the real player scene on tagged floors and listens to the noises
## its body makes.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
const WOOD: SurfaceMaterial = preload("res://src/world/surfaces/wood.tres")
const FOLEY: FoleySettings = preload("res://src/player/default_foley_settings.tres")
const REMOTE_PEER_ID: int = 2
const SETTLE_FRAMES: int = 70
const ACTIONS: Array[StringName] = [&"move_forward", &"jump", &"sprint", &"crouch"]
## Remote updates a second, and how fast the remote player is walked, m/s.
const SEND_RATE: float = 20.0
const WALK_SPEED: float = 3.0
## Farther than a body gets between one footfall and the next, m.
const STRIDE_ALLOWANCE: float = 1.5

## Every noise made: [sound, world position, loudness, maker].
var _heard: Array[Array] = []


func before_each() -> void:
	WorldOrigin.reset()
	_heard.clear()
	EventBus.noise_made.connect(_on_noise_made)


func after_each() -> void:
	EventBus.noise_made.disconnect(_on_noise_made)
	for action: StringName in ACTIONS:
		Input.action_release(action)
	WorldOrigin.reset()


func _on_noise_made(sound: SoundSet, at: Vector3, loudness: float, maker: int) -> void:
	_heard.append([sound, at, loudness, maker])


func _floor(surface: SurfaceMaterial, centre: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	shape.shape = box
	body.add_child(shape)
	body.position = centre + Vector3(0.0, -0.5, 0.0)
	if surface != null:
		body.set_meta(SurfaceMaterial.META_KEY, surface)
	add_child_autofree(body)
	return body


func _spawn(authority: int = NetManager.HOST_PEER_ID) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.set_multiplayer_authority(authority)
	add_child_autofree(player)
	return player


## A local player that has landed from its spawn and gone quiet.
func _spawn_settled() -> Player:
	var player: Player = _spawn()
	await wait_physics_frames(SETTLE_FRAMES)
	_heard.clear()
	return player


func _heard_of(sound: SoundSet) -> Array[Array]:
	return _heard.filter(func(noise: Array) -> bool: return noise[0] == sound)


func test_walking_makes_a_footfall_of_what_is_underfoot_for_every_step_taken() -> void:
	_floor(STONE)
	var player: Player = await _spawn_settled()
	var steps_before: int = player.get_movement_state().step_count
	Input.action_press(&"move_forward")
	await wait_physics_frames(120)
	var steps: int = player.get_movement_state().step_count - steps_before
	var footfalls: Array[Array] = _heard_of(STONE.footstep_sound)
	assert_gt(steps, 3, "it walked")
	assert_eq(footfalls.size(), steps)
	var last: Array = footfalls[-1]
	assert_almost_eq(last[2] as float, FOLEY.walk_loudness, 0.05, "at a walk")
	assert_eq(last[3], player.get_multiplayer_authority(), "its own noise")
	var since: float = (last[1] as Vector3).distance_to(player.get_world_position())
	assert_lt(since, STRIDE_ALLOWANCE, "made where it stood, less than a stride ago")


func test_a_sprint_is_louder_than_a_walk_and_a_crouch_quieter() -> void:
	_floor(STONE)
	var player: Player = await _spawn_settled()
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await wait_physics_frames(150)
	var sprinting: float = _heard_of(STONE.footstep_sound)[-1][2]
	Input.action_release(&"sprint")
	Input.action_press(&"crouch")
	await wait_physics_frames(150)
	var crouched: float = _heard_of(STONE.footstep_sound)[-1][2]
	assert_gt(sprinting, 0.9)
	assert_lt(crouched, FOLEY.walk_loudness * 0.6)
	assert_gt(_heard_of(FOLEY.gear_shift).size(), 0, "and its gear shifted as it changed pace")
	assert_true(player.is_grounded())


func test_a_jump_is_heard_leaving_the_ground_and_again_coming_down() -> void:
	_floor(WOOD)
	await _spawn_settled()
	Input.action_press(&"jump")
	await wait_physics_frames(3)
	Input.action_release(&"jump")
	assert_eq(_heard_of(WOOD.footstep_sound).size(), 1, "the push off")
	assert_almost_eq(_heard[0][2] as float, FOLEY.jump_loudness, 0.0001)
	await wait_physics_frames(80)
	assert_eq(_heard_of(WOOD.footstep_sound).size(), 2, "the feet coming down")
	assert_eq(_heard_of(FOLEY.land).size(), 1, "and the body with them")


func test_the_sound_changes_with_the_ground() -> void:
	_floor(STONE, Vector3(0.0, 0.0, 0.0))
	_floor(WOOD, Vector3(100.0, 0.0, 0.0))
	var player: Player = await _spawn_settled()
	var foley: PlayerFoley = player.get_node("Foley")
	assert_eq(foley.surface_under(player), STONE)
	player.global_position = Vector3(100.0, 0.0, 0.0)
	assert_eq(foley.surface_under(player), WOOD)
	player.global_position = Vector3(300.0, 0.0, 0.0)
	assert_null(foley.surface_under(player), "nothing underfoot")


func test_ground_with_no_material_gives_no_footfall_rather_than_a_stand_in() -> void:
	_floor(null)
	var player: Player = await _spawn_settled()
	Input.action_press(&"move_forward")
	await wait_physics_frames(90)
	assert_gt(player.get_movement_state().step_count, 2, "it walked")
	for noise: Array in _heard:
		assert_false(String((noise[0] as SoundSet).id).begins_with("footstep"))


func test_another_peers_player_is_heard_walking_from_the_updates_it_sends() -> void:
	_floor(STONE)
	var player: Player = _spawn(REMOTE_PEER_ID)
	var flags: int = PlayerStateFlags.pack(PlayerStance.Kind.STAND, true, false, false)
	var started: float = NetManager.local_time()
	var sent: int = 0
	while NetManager.local_time() - started < 2.5:
		var now: float = NetManager.local_time()
		while sent / SEND_RATE <= now - started:
			var at: Vector3 = Vector3(0.0, 0.0, -WALK_SPEED * sent / SEND_RATE)
			player.push_remote_state(started + sent / SEND_RATE, now, at, 0.0, 0.0, flags)
			sent += 1
		await wait_process_frames(1)
	var footfalls: Array[Array] = _heard_of(STONE.footstep_sound)
	assert_eq(footfalls.size(), player.get_movement_state().step_count, "one for every step")
	assert_gt(footfalls.size(), 4)
	assert_eq(footfalls[-1][3], REMOTE_PEER_ID, "theirs, so heard out in the world")
	assert_almost_eq(footfalls[-1][2] as float, FOLEY.walk_loudness, 0.1)
	var feet: Vector3 = player.get_world_position()
	assert_lt((footfalls[-1][1] as Vector3).distance_to(feet), STRIDE_ALLOWANCE)


func test_another_peers_player_is_heard_crouching_and_raising_its_weapon() -> void:
	_floor(STONE)
	var player: Player = _spawn(REMOTE_PEER_ID)
	var standing: int = PlayerStateFlags.pack(PlayerStance.Kind.STAND, true, false, false)
	var crouched_aiming: int = PlayerStateFlags.pack(PlayerStance.Kind.CROUCH, true, true, false)
	var started: float = NetManager.local_time()
	for update: int in 30:
		var now: float = NetManager.local_time()
		var flags: int = standing if update < 10 else crouched_aiming
		player.push_remote_state(now, now, Vector3.ZERO, 0.0, 0.0, flags)
		await wait_seconds(1.0 / SEND_RATE)
	assert_gt(NetManager.local_time() - started, 1.0)
	var shifts: Array[Array] = _heard_of(FOLEY.gear_shift)
	assert_between(shifts.size(), 1, 2, "the crouch and the weapon coming up")
	assert_eq(shifts[0][3], REMOTE_PEER_ID)
