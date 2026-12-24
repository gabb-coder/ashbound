extends GutTest
## The real player and a real animal on Cold Acre's solids: over the edge of
## the tiles, up the step into the house and through its doors, the gate and
## the byre, without being held up anywhere.

const SOLIDS: PackedScene = preload("res://src/world/story/cold_acre_solids.tscn")
const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const BLIND_SCENE: PackedScene = preload("res://src/enemies/fetcher_blind.tscn")
const DIRT: SurfaceMaterial = preload("res://src/world/surfaces/dirt.tres")
const TICKS: int = 60
const SETTLE: int = 20
## Up to speed after this long, s.
const GETS_GOING: float = 1.0
## Below this share of its speed it is held up, and no edge may do that for
## longer than so many ticks: up the step into the house at a crouch takes
## nine, at a walk one. Nothing may all but stop it.
const HELD_UP: float = 0.75
const LONGEST_HELD: int = 10
const STOPPED: float = 0.35
## Physics runs so many times faster than the clock, with ticks of the usual
## length.
const HASTE: int = 8
const FLOOR: float = 0.12
const TILES: float = 0.03
const TARGET_ID: int = 5 << 40
const ANIMAL_PACE: float = 3.0
const ACTIONS: Array[StringName] = [&"move_forward", &"sprint", &"crouch", &"jump"]
## How thick the byre's walls are, m; how high up one is out of the animals'
## reach, m; and how long after the first jump the second is pressed, ticks.
const BYRE_WALL: float = 0.45
const OUT_OF_REACH: float = 1.3
const JUMP_AGAIN: Array[int] = [8, 14, 24]

var _heard: Dictionary[StringName, int] = {}


func before_each() -> void:
	WorldOrigin.reset()
	_heard.clear()
	Engine.physics_ticks_per_second = TICKS * HASTE
	Engine.time_scale = HASTE
	EventBus.noise_made.connect(_on_noise_made)
	var ground: StaticBody3D = StaticBody3D.new()
	var holder: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(100.0, 1.0, 100.0)
	holder.shape = box
	ground.add_child(holder)
	ground.position.y = -0.5
	ground.set_meta(SurfaceMaterial.META_KEY, DIRT)
	add_child_autofree(ground)
	add_child_autofree(SOLIDS.instantiate())


func after_each() -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = TICKS
	# Its stamps ran ahead of the clock, and never go back by themselves.
	Combat.lag_compensation._clock.reset()
	EventBus.noise_made.disconnect(_on_noise_made)
	for action: StringName in ACTIONS:
		Input.action_release(action)
	WorldOrigin.reset()


func _on_noise_made(sound: SoundSet, _at: Vector3, _loudness: float, _maker: int) -> void:
	_heard[sound.id] = _heard.get(sound.id, 0) + 1


## Walks the player from `from` straight to `to` (x and z) with the key held.
## Returns where its feet were at each tick; fails if anything held it up.
func _walk(from: Vector2, to: Vector2, how: StringName = &"") -> PackedVector3Array:
	var player: Player = PLAYER_SCENE.instantiate()
	player.position = Vector3(from.x, 0.2, from.y)
	var way: Vector2 = (to - from).normalized()
	player.rotation.y = atan2(-way.x, -way.y)
	add_child_autofree(player)
	await wait_physics_frames(SETTLE)
	if how != &"":
		Input.action_press(how)
	Input.action_press(&"move_forward")
	var feet: PackedVector3Array = []
	var speeds: PackedFloat32Array = []
	for tick: int in 10 * TICKS:
		await get_tree().physics_frame
		var at: Vector3 = player.global_position
		var along: float = 0.0 if feet.is_empty() else way.dot(
			Vector2(at.x - feet[-1].x, at.z - feet[-1].z)) * TICKS
		feet.append(at)
		if tick > GETS_GOING * TICKS:
			speeds.append(along)
		if way.dot(Vector2(at.x, at.z) - to) >= 0.0:
			break
	Input.action_release(&"move_forward")
	if how != &"":
		Input.action_release(how)
	var there: Vector2 = Vector2(feet[-1].x, feet[-1].z)
	assert_lt(there.distance_to(to), 0.3, "from %s it gets to %s" % [from, to])
	assert_lte(_held_up(speeds, HELD_UP), LONGEST_HELD, "ticks held up on the way to %s" % to)
	assert_eq(_held_up(speeds, STOPPED), 0, "nor all but stopped")
	player.free()
	return feet


## For how many ticks it was below `share` of its usual speed.
static func _held_up(speeds: PackedFloat32Array, share: float) -> int:
	var sorted: PackedFloat32Array = speeds.duplicate()
	sorted.sort()
	var usual: float = sorted[floori(sorted.size() / 2.0)]
	var held: int = 0
	for speed: float in speeds:
		held += 1 if speed < usual * share else 0
	return held


## The greatest change of height from one tick to the next.
static func _jolt(feet: PackedVector3Array) -> float:
	var worst: float = 0.0
	for index: int in range(1, feet.size()):
		worst = maxf(worst, absf(feet[index].y - feet[index - 1].y))
	return worst


func test_in_by_the_north_door_one_steps_up_onto_the_planks() -> void:
	for how: StringName in [&"", &"sprint", &"crouch"]:
		var feet: PackedVector3Array = await _walk(Vector2(9.5, -15.0), Vector2(9.5, -7.0), how)
		assert_almost_eq(feet[0].y, 0.0, 0.01)
		assert_almost_eq(feet[-1].y, FLOOR, 0.01, "on the planks")
	assert_true(_heard.has(&"footstep_wood"))


func test_out_by_the_west_doorway_and_over_the_edge_of_the_tiles() -> void:
	for how: StringName in [&"", &"sprint", &"crouch"]:
		var out: PackedVector3Array = await _walk(Vector2(12.0, -6.0), Vector2(1.0, -6.0), how)
		assert_almost_eq(out[0].y, FLOOR, 0.01)
		assert_almost_eq(out[-1].y, TILES, 0.01, "on the tiles")
		var back: PackedVector3Array = await _walk(Vector2(1.0, -6.0), Vector2(12.0, -6.0), how)
		assert_almost_eq(back[-1].y, FLOOR, 0.01, "and in again")
	assert_true(_heard.has(&"footstep_tile"), "the tiles crack")


## The player's body is 0.8 m wide and the north door 1.0: hardly anybody
## takes it in the middle. Whoever comes so far to one side brushes its wall on
## the step, and has to be led in by it.
func test_nobody_is_held_up_who_takes_a_door_to_one_side() -> void:
	for how: StringName in [&"", &"crouch"]:
		for aside: float in [-0.3, -0.2, 0.2, 0.3]:
			await _brush(Vector2(9.5 + aside, -14.0), Vector2(9.5 + aside, -9.8), how)
		for aside: float in [-0.85, -0.45, 0.4, 0.8]:
			await _brush(Vector2(6.0, -6.0 + aside), Vector2(9.4, -6.0 + aside), how)


## Pushes straight on from `from` to beyond `to`, never steering.
func _brush(from: Vector2, to: Vector2, how: StringName) -> void:
	var player: Player = PLAYER_SCENE.instantiate()
	player.position = Vector3(from.x, 0.2, from.y)
	var way: Vector2 = (to - from).normalized()
	player.rotation.y = atan2(-way.x, -way.y)
	add_child_autofree(player)
	await wait_physics_frames(SETTLE)
	if how != &"":
		Input.action_press(how)
	Input.action_press(&"move_forward")
	var is_through: bool = false
	for tick: int in 5 * TICKS:
		await get_tree().physics_frame
		var at: Vector2 = Vector2(player.global_position.x, player.global_position.z)
		is_through = is_through or way.dot(at - to) >= 0.0
		if is_through:
			break
	Input.action_release(&"move_forward")
	if how != &"":
		Input.action_release(how)
	assert_true(is_through, "from %s %s it gets in, and not only to %s" % [from, how, player.global_position])
	player.free()


func test_the_edge_of_the_tiles_is_no_step() -> void:
	for at: Array in [
		[Vector2(7.5, 0.5), Vector2(2.0, 0.5)], [Vector2(-16.0, -17.0), Vector2(-16.0, -10.0)],
	]:
		var on: PackedVector3Array = await _walk(at[0], at[1])
		assert_almost_eq(on[-1].y, TILES, 0.01)
		assert_lte(_jolt(on), TILES + 0.005)
		var off: PackedVector3Array = await _walk(at[1], at[0])
		assert_almost_eq(off[-1].y, 0.0, 0.01)


func test_through_the_gate_the_byre_and_from_room_to_room() -> void:
	await _walk(Vector2(-4.0, -2.0), Vector2(-4.0, 6.0), &"sprint")
	await _walk(Vector2(3.6, -11.0), Vector2(3.6, -17.0))
	var feet: PackedVector3Array = await _walk(Vector2(14.0, -5.75), Vector2(18.2, -5.75))
	assert_almost_eq(feet[-1].y, FLOOR, 0.01, "one floor")


## On a wall nothing in the yard could reach him.
func test_nobody_gets_up_on_a_wall_of_the_byre() -> void:
	for at: Array in [
		[Vector2(-1.0, -11.5), Vector2(-1.0, -14.725)], [Vector2(-9.5, -11.5), Vector2(-9.5, -14.725)],
		[Vector2(5.25, -11.5), Vector2(5.25, -14.725)], [Vector2(1.0, -22.5), Vector2(1.0, -19.275)],
		[Vector2(-9.0, -22.5), Vector2(-9.0, -19.275)], [Vector2(9.0, -17.0), Vector2(5.775, -17.0)],
		[Vector2(-17.0, -17.0), Vector2(-13.775, -17.0)], [Vector2(-7.6, -16.0), Vector2(-7.6, -19.275)],
		[Vector2(1.0, -15.6), Vector2(1.0, -19.275)], [Vector2(1.0, -18.3), Vector2(1.0, -14.725)],
	]:
		for again: int in JUMP_AGAIN:
			await _climb(at[0], at[1], again)


## Runs from `from` at the wall whose middle is `wall`, jumping at it, and
## once more `again` ticks later, holding on forward.
func _climb(from: Vector2, wall: Vector2, again: int) -> void:
	var player: Player = PLAYER_SCENE.instantiate()
	player.position = Vector3(from.x, 0.2, from.y)
	var way: Vector2 = (wall - from).normalized()
	player.rotation.y = atan2(-way.x, -way.y)
	add_child_autofree(player)
	await wait_physics_frames(SETTLE)
	Input.action_press(&"move_forward")
	var jumped: int = -1
	var highest: float = 0.0
	for tick: int in 4 * TICKS:
		await get_tree().physics_frame
		var at: Vector2 = Vector2(player.global_position.x, player.global_position.z)
		var short_of: float = way.dot(wall - at)
		if jumped < 0 and (short_of < 1.4 or tick > 2 * TICKS):
			jumped = tick
			Input.action_press(&"jump")
		elif jumped >= 0 and tick == jumped + 3:
			Input.action_release(&"jump")
		elif jumped >= 0 and tick == jumped + again:
			Input.action_press(&"jump")
		elif jumped >= 0 and tick == jumped + again + 3:
			Input.action_release(&"jump")
		if absf(short_of) <= BYRE_WALL * 0.5:
			highest = maxf(highest, player.global_position.y)
	Input.action_release(&"move_forward")
	assert_lt(highest, OUT_OF_REACH, "at %s from %s, again after %d" % [wall, from, again])
	player.free()


func test_an_animal_goes_over_the_same_edges() -> void:
	for at: Array in [
		[Vector2(-1.0, -6.0), Vector2(13.0, -6.0), FLOOR], [Vector2(13.0, -6.0), Vector2(-1.0, -6.0), TILES],
		[Vector2(-16.0, -18.0), Vector2(-16.0, -9.0), TILES], [Vector2(-4.0, -2.0), Vector2(-4.0, 7.0), 0.0],
		[Vector2(3.6, -11.0), Vector2(3.6, -17.0), 0.0], [Vector2(14.0, -5.75), Vector2(17.3, -5.75), FLOOR],
	]:
		await _drive(at[0], at[1], at[2])


## Drives a blind fetcher straight from `from` to `to` at a trot.
func _drive(from: Vector2, to: Vector2, ends_at: float) -> void:
	var way: Vector3 = Vector3(to.x - from.x, 0.0, to.y - from.y).normalized()
	var yaw: float = MonsterMotor.yaw_of(way)
	var monster: Monster = BLIND_SCENE.instantiate()
	monster.prepare(TARGET_ID, MonsterKinds.FETCHER_BLIND, -1, false, Combat.enemies)
	monster.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(from.x, 0.13, from.y))
	add_child(monster)
	await wait_physics_frames(SETTLE)
	monster.thinking.connect(func(delta: float) -> void: monster.drive(way * ANIMAL_PACE, yaw, delta))
	var airborne: int = 0
	var speeds: PackedFloat32Array = []
	var before: Vector3 = monster.global_position
	for tick: int in 10 * TICKS:
		await get_tree().physics_frame
		var at: Vector3 = monster.global_position
		if tick > GETS_GOING * TICKS:
			speeds.append(way.dot(at - before) * TICKS)
		airborne += 0 if monster.is_on_floor() else 1
		before = at
		if way.dot(at - Vector3(to.x, 0.0, to.y)) >= 0.0:
			break
	assert_lt(Vector2(before.x, before.z).distance_to(to), 0.3, "%s gets to %s" % [from, to])
	assert_almost_eq(before.y, ends_at, 0.02, "at %s" % to)
	assert_eq(airborne, 0, "never off its feet")
	assert_eq(_held_up(speeds, HELD_UP), 0, "nor held up")
	monster.free()
