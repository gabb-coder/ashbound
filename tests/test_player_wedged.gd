extends GutTest
## The real player jammed between solids it can stand on none of: it stands
## there, gets out, and cannot use any of it to climb. The boxes are those of
## two rocks in the open world that once held a player for good.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const FOLEY: FoleySettings = preload("res://src/player/default_foley_settings.tres")
const SECOND: int = 60
const REMOTE_PEER_ID: int = 2
## Remote updates a second.
const SEND_RATE: float = 20.0
const ACTIONS: Array[StringName] = [&"move_forward", &"jump"]
## Two boxes of one bed that cross: their upright edges make a notch in which
## the engine holds a capsule fast. Turned, then where from the player's feet,
## then how large, m.
const NOTCH: Array[Array] = [
	[
		Quaternion(-0.0290, 0.9050, 0.1867, -0.3811), Vector3(-0.310, -0.847, -2.233),
		Vector3(1.657, 4.974, 1.447),
	],
	[
		Quaternion(-0.0290, 0.9050, 0.1867, -0.3811), Vector3(-0.310, -0.847, -2.233),
		Vector3(1.193, 4.974, 2.010),
	],
]
## Three rocks with a gap between them that is too narrow for the feet.
const GAP: Array[Array] = [
	[
		Quaternion(-0.1449, -0.2809, 0.0878, 0.9447), Vector3(1.118, -0.649, -1.532),
		Vector3(2.098, 2.321, 3.367),
	],
	[
		Quaternion(-0.1314, -0.2964, 0.0405, 0.9451), Vector3(-0.733, -1.098, -1.536),
		Vector3(2.851, 1.683, 1.755),
	],
	[
		Quaternion(-0.1388, -0.3154, 0.0567, 0.9371), Vector3(1.677, -0.718, 0.691),
		Vector3(2.242, 2.460, 1.406),
	],
]

var _player: Player
var _landings: Array[float] = []
## Every scrape of a body working loose: [world position, loudness, maker].
var _scrapes: Array[Array] = []


func before_each() -> void:
	WorldOrigin.reset()
	_landings.clear()
	_scrapes.clear()
	EventBus.noise_made.connect(_on_noise_made)


func after_each() -> void:
	EventBus.noise_made.disconnect(_on_noise_made)
	for action: StringName in ACTIONS:
		Input.action_release(action)
	WorldOrigin.reset()


func _on_noise_made(sound: SoundSet, at: Vector3, loudness: float, maker: int) -> void:
	if sound == FOLEY.land:
		_landings.append(loudness)
	elif sound == FOLEY.wedge_scrape:
		_scrapes.append([at, loudness, maker])


func _box(turned: Quaternion, at: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var holder: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	holder.shape = box
	body.add_child(holder)
	body.transform = Transform3D(Basis(turned.normalized()), at)
	body.set_meta(SurfaceMaterial.META_KEY, preload("res://src/world/surfaces/stone.tres"))
	add_child_autofree(body)


func _rocks(boxes: Array[Array]) -> void:
	for box: Array in boxes:
		_box(box[0], box[1], box[2])


func _floor(height: float) -> void:
	_box(Quaternion.IDENTITY, Vector3(0.0, height - 0.5, 0.0), Vector3(60.0, 1.0, 60.0))


func _drop(at: Vector3) -> void:
	_player = PLAYER_SCENE.instantiate()
	_player.position = at
	add_child_autofree(_player)


func _hold() -> WedgeHold:
	return _player._locomotion._ground.wedge.hold


## Two faces that lean apart by `lean` degrees each, the feet of a body between
## them `gap` m from meeting nothing.
func _pit(lean: float, gap: float) -> void:
	for side: float in [-1.0, 1.0]:
		var turned: Quaternion = Quaternion(Vector3.FORWARD, deg_to_rad(lean) * side)
		var face: Vector3 = Vector3(side * gap * 0.5, 0.0, 0.0)
		_box(turned, face + turned * Vector3(side * 0.5, 0.0, 0.0), Vector3(1.0, 6.0, 8.0))


## Runs and jumps toward `yaw` for `seconds`, and returns the highest the feet
## get.
func _run(yaw: float, seconds: float) -> float:
	var highest: float = -INF
	_player.rotation.y = yaw
	Input.action_press(&"move_forward")
	for tick: int in roundi(seconds * SECOND):
		if tick % 20 == 0:
			Input.action_press(&"jump")
		elif tick % 20 == 4:
			Input.action_release(&"jump")
		await get_tree().physics_frame
		highest = maxf(highest, _player.position.y)
	for action: StringName in ACTIONS:
		Input.action_release(action)
	return highest


func test_a_body_held_fast_in_a_notch_comes_out_by_itself() -> void:
	_rocks(NOTCH)
	_floor(-0.6)
	_drop(Vector3.ZERO)
	var slowest_fall: float = 0.0
	for _tick: int in 2 * SECOND:
		await get_tree().physics_frame
		slowest_fall = minf(slowest_fall, _player.velocity.y)
	assert_true(_player.is_grounded())
	assert_gt(slowest_fall, -4.5, "it never falls faster than from there")
	assert_almost_eq(_player.position.y, -0.6, 0.02, "down on the floor")
	assert_lt(Vector2(_player.position.x, _player.position.z).length(), 0.4)
	await _run(PI, 1.0)
	assert_gt(_player.position.z, 1.5)


func test_working_loose_is_heard_by_how_far_it_goes() -> void:
	_rocks(NOTCH)
	_floor(-0.6)
	_drop(Vector3.ZERO)
	var due: int = 0
	var far: float = 0.0
	var next_at: float = 0.0
	for _tick: int in 2 * SECOND:
		await get_tree().physics_frame
		var eased: float = _hold().eased
		if eased <= 0.0 or eased < far:
			next_at = 0.0
		if eased > 0.0 and eased != far and eased >= next_at:
			due += 1
			next_at = eased + FOLEY.wedge_scrape_distance
		far = eased
		assert_eq(_player.get_state_flags() & PlayerStateFlags.WORKING_LOOSE != 0, eased > 0.0)
	assert_gt(due, 0, "it was eased out")
	assert_eq(_scrapes.size(), due)
	for scrape: Array in _scrapes:
		assert_lt((scrape[0] as Vector3).length(), 1.0, "where the body is")
		assert_eq(scrape[2], _player.get_multiplayer_authority())
	_scrapes.clear()
	await _run(PI, 1.0)
	assert_gt(_player.position.z, 1.5)
	assert_eq(_scrapes.size(), 0, "nor does it scrape where it walks free")


func test_the_long_way_out_goes_on_being_heard_and_no_monster_comes_for_it() -> void:
	_floor(0.0)
	_drop(Vector3(0.0, 0.02, 0.0))
	await wait_physics_frames(SECOND / 4)
	_scrapes.clear()
	var way: Vector3 = Vector3(0.0, 0.95, 0.0)
	_hold().ease_out(way)
	await wait_physics_frames(3 * SECOND)
	assert_eq(_scrapes.size(), 1 + floori(way.length() / FOLEY.wedge_scrape_distance))
	for scrape: Array in _scrapes:
		assert_lt(scrape[1], FOLEY.crawl_loudness, "quieter than a body that is dragged")
		assert_lt(FOLEY.wedge_scrape.hearing_distance(scrape[1]), 3.0)


func test_a_key_held_on_the_way_out_makes_no_footfalls() -> void:
	_floor(0.0)
	_drop(Vector3(0.0, 0.02, 0.0))
	await wait_physics_frames(SECOND / 4)
	_hold().ease_out(Vector3(0.0, 0.95, 0.0))
	Input.action_press(&"move_forward")
	# From the second step on it is known to be on its way.
	await wait_physics_frames(2)
	var state: MovementState = _player.get_movement_state()
	var phase: float = state.stride_phase
	await wait_physics_frames(SECOND)
	assert_gt(state.eased, 0.4, "still on its way")
	assert_eq(state.stride_phase, phase, "its feet carry it nowhere")
	Input.action_release(&"move_forward")


## What the others are sent is where the body is and that it works itself
## loose.
func test_another_peers_player_is_heard_working_loose() -> void:
	_floor(0.0)
	_player = PLAYER_SCENE.instantiate()
	_player.set_multiplayer_authority(REMOTE_PEER_ID)
	add_child_autofree(_player)
	var stand: PlayerStance.Kind = PlayerStance.Kind.STAND
	var speed: float = _player.movement_settings.wedge_ease_speed
	var started: float = NetManager.local_time()
	var steps: int = 0
	for update: int in roundi(2.5 * SEND_RATE):
		# Held for half a second, out in the next one and a half, then still.
		var now: float = NetManager.local_time()
		var out: float = clampf(now - started - 0.5, 0.0, 1.5)
		var flags: int = PlayerStateFlags.pack(
			stand, true, false, false, out > 0.0 and out < 1.5
		)
		_player.push_remote_state(now, now, Vector3.UP * out * speed, 0.0, 0.0, flags)
		await wait_seconds(1.0 / SEND_RATE)
		if out == 0.0:
			assert_eq(_scrapes.size(), 0, "not while it is held")
		steps = _player.get_movement_state().step_count
	assert_between(_scrapes.size(), 2, 3)
	assert_eq(_scrapes[0][2], REMOTE_PEER_ID)
	assert_eq(_scrapes[0][1], FOLEY.wedge_scrape_loudness)
	assert_eq(steps, 0, "and takes no steps")
	assert_eq(_player.get_movement_state().eased, 0.0)


func test_one_that_keeps_running_into_the_notch_can_always_turn_back() -> void:
	_rocks(NOTCH)
	_floor(-0.6)
	_drop(Vector3(0.0, -0.5, 1.5))
	await wait_physics_frames(SECOND / 4)
	await _run(0.0, 4.0)
	assert_lt(_player.position.z, 0.4, "it is in there")
	await _run(PI, 1.5)
	assert_gt(_player.position.z, 1.5)


func test_one_that_cannot_put_its_feet_down_stands_in_the_gap_and_walks_out() -> void:
	_rocks(GAP)
	_floor(-0.7)
	_drop(Vector3(0.0, 0.02, 0.0))
	await wait_physics_frames(SECOND)
	assert_true(_hold().is_held)
	assert_true(_player.is_grounded())
	assert_eq(_player.velocity.y, 0.0)
	assert_eq(_landings.size(), 0, "it has not fallen, so nothing lands")
	assert_eq(_scrapes.size(), 0, "nor does it scrape while it stands there")
	assert_eq(_player.get_movement_state().stance, PlayerStance.Kind.STAND)
	var flags: int = _player.get_state_flags()
	assert_true(PlayerStateFlags.is_on_floor(flags), "others see it stand")
	var out: bool = false
	for turn: int in 8:
		await _run(TAU * turn / 8.0, 0.7)
		out = out or Vector2(_player.position.x, _player.position.z).length() > 1.0
	assert_true(out)


func test_between_two_faces_it_stands_quietly_and_can_jump() -> void:
	# Two it can only take for walls, and two it would slide down.
	for lean: float in [10.0, 30.0]:
		_pit(lean, 0.5)
		_drop(Vector3(0.0, 0.8, 0.0))
		await wait_physics_frames(SECOND)
		assert_true(_player.is_grounded())
		assert_eq(_player.velocity.y, 0.0)
		var held_at: float = _player.position.y
		_landings.clear()
		await wait_physics_frames(SECOND)
		assert_almost_eq(_player.position.y, held_at, 0.01)
		assert_eq(_landings.size(), 0, "nothing lands that does not fall")

		Input.action_press(&"jump")
		var highest: float = held_at
		for _tick: int in SECOND:
			await get_tree().physics_frame
			highest = maxf(highest, _player.position.y)
		Input.action_release(&"jump")
		var jump: float = _player.movement_settings.jump_height
		assert_almost_eq(highest - held_at, jump, 0.05, "leaning %d degrees" % lean)
		assert_almost_eq(_player.position.y, held_at, 0.05, "and back it comes")
		# It walks along between them as well, and out at the end.
		await _run(0.0, 3.0)
		assert_lt(_player.position.z, -4.0)
		for child: Node in get_children():
			if child is Node3D:
				child.free()


func test_what_it_lands_with_is_the_fall_it_had() -> void:
	_pit(10.0, 0.5)
	_drop(Vector3(0.0, 2.2, 0.0))
	var fastest: float = 0.0
	var landed: float = 0.0
	for _tick: int in 2 * SECOND:
		await get_tree().physics_frame
		if _player.get_movement_state().landing_speed > 0.0:
			landed = _player.get_movement_state().landing_speed
		if landed == 0.0:
			fastest = maxf(fastest, -_player.velocity.y)
	assert_gt(landed, 3.0)
	assert_lt(landed, sqrt(2.0 * 9.81 * 2.2))
	assert_eq(_landings.size(), 1, "heard once")


func test_a_body_pressed_against_a_wall_in_the_air_falls_as_ever() -> void:
	_box(Quaternion.IDENTITY, Vector3(0.0, 0.0, -1.0), Vector3(20.0, 60.0, 1.0))
	_drop(Vector3(0.0, 20.0, -0.09))
	Input.action_press(&"move_forward")
	var held: int = 0
	for _tick: int in SECOND:
		await get_tree().physics_frame
		held += 1 if _hold().is_held or _player.is_grounded() else 0
	assert_eq(held, 0)
	assert_almost_eq(_player.position.y, 20.0 - 0.5 * 9.81, 0.35)


func test_no_corner_or_pair_of_walls_is_a_ladder() -> void:
	# Two far walls, two that only just let a body through, and a corner of 50
	# degrees that it is pressed into.
	for way: Array in [[3.0, 0.0], [0.82, 0.0], [0.9, 25.0]]:
		_floor(0.0)
		for side: float in [-1.0, 1.0]:
			var turned: Quaternion = Quaternion(Vector3.UP, deg_to_rad(way[1]) * side)
			var out: Vector3 = Vector3(side * (float(way[0]) * 0.5 + 0.5), 10.0, 0.0)
			_box(turned, turned * out, Vector3(1.0, 20.0, 6.0))
		_drop(Vector3(0.0, 0.05, 0.0))
		await wait_physics_frames(SECOND / 4)
		var highest: float = 0.0
		for turn: int in 4:
			highest = maxf(highest, await _run(PI * 0.5 * turn, 1.5))
		assert_lt(highest, _player.movement_settings.jump_height + 0.15, "walls %s" % [way])
		for child: Node in get_children():
			if child is Node3D:
				child.free()


func test_the_notch_is_no_ladder_either() -> void:
	_rocks(NOTCH)
	_floor(-0.6)
	_drop(Vector3(0.0, -0.5, 1.0))
	await wait_physics_frames(SECOND / 4)
	var highest: float = -INF
	for turn: int in 8:
		highest = maxf(highest, await _run((turn % 3 - 1) * 0.4, 1.0))
	assert_lt(highest, -0.6 + _player.movement_settings.jump_height + 0.5)


func test_pushing_at_a_wall_does_not_shift_a_body_off_it() -> void:
	_floor(0.0)
	_box(Quaternion.IDENTITY, Vector3(0.0, 2.0, -1.5), Vector3(6.0, 4.0, 1.0))
	_drop(Vector3(0.0, 0.05, 0.0))
	Input.action_press(&"move_forward")
	await wait_physics_frames(SECOND)
	var at: Vector3 = _player.position
	var moved: float = 0.0
	for _tick: int in SECOND:
		await get_tree().physics_frame
		moved = maxf(moved, at.distance_to(_player.position))
	assert_lt(moved, 0.005)
	assert_almost_eq(at.z, -0.6, 0.02)
