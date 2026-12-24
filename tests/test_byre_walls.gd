extends GutTest
## The real player with nothing but the keys at the walls of the byre on Cold
## Acre: from the ground outside, from its floor, and by way of whatever stands
## in it, nobody gets to where the animals cannot reach him.

const SOLIDS: PackedScene = preload("res://src/world/story/cold_acre_solids.tscn")
const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const DIRT: SurfaceMaterial = preload("res://src/world/surfaces/dirt.tres")
const TICKS: int = 60
const SETTLE: int = 20
## Physics runs so many times faster than the clock, with ticks of the usual
## length.
const HASTE: int = 8
const ACTIONS: Array[StringName] = [&"move_forward", &"sprint", &"jump"]
## How thick the walls are, m; how high up one is out of the animals' reach, m;
## and how long after the first jump the second is pressed, ticks.
const BYRE_WALL: float = 0.45
const OUT_OF_REACH: float = 1.3
const JUMP_AGAIN: Array[int] = [8, 14, 24]
## The byre inside its walls (x and z), and how close to them one starts, m.
const INSIDE: Rect2 = Rect2(-13.55, -19.05, 19.1, 4.1)
const CLEAR: float = 0.45
## Pressing jump again and again, so many ticks apart, for so long, s.
const EVERY: Array[int] = [16, 20, 26, 35]
const KEEPS_AT_IT: float = 6.0
const APART: float = 0.4
const WANDERERS: int = 40
const WANDERS: float = 60.0
## A wanderer takes another way so often, ticks.
const TURNS_EVERY: int = 70


func before_each() -> void:
	WorldOrigin.reset()
	Engine.physics_ticks_per_second = TICKS * HASTE
	Engine.time_scale = HASTE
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
	for action: StringName in ACTIONS:
		Input.action_release(action)
	WorldOrigin.reset()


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


## Players in a row along the byre, one before every post, on the manger and
## between them, run at each of its walls and jump all the while.
func test_nor_by_way_of_what_stands_in_it() -> void:
	var middle: Vector2 = INSIDE.get_center()
	for every: int in EVERY:
		for way: Vector2 in [Vector2.UP, Vector2.DOWN]:
			await _all_jump(way, middle.y, every)
			await _all_jump(way, INSIDE.position.y + CLEAR, every)


## All of them run `way` (x and z) from `from_z`, jumping every `every` ticks.
func _all_jump(way: Vector2, from_z: float, every: int) -> void:
	var row: Array[Player] = []
	var x: float = INSIDE.position.x + CLEAR
	while x < INSIDE.end.x - CLEAR:
		row.append(_one_of_many(Vector2(x, from_z), way.angle()))
		x += APART
	var highest: Dictionary[int, float] = {}
	await _keep_jumping(row, every, roundi(KEEPS_AT_IT * TICKS), highest, Callable())
	_assert_none_up(row, highest, "every %d ticks towards %s" % [every, way])


func test_nor_by_wandering_about_in_it() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var crowd: Array[Player] = []
	var room: Rect2 = INSIDE.grow(-CLEAR)
	for index: int in WANDERERS:
		var at: Vector2 = room.position + room.size * Vector2(rng.randf(), rng.randf())
		crowd.append(_one_of_many(at, rng.randf() * TAU))
	var turn: Callable = func(tick: int) -> void:
		for index: int in crowd.size():
			if (tick + index * 7) % TURNS_EVERY == 0:
				crowd[index].rotation.y = rng.randf() * TAU
	var highest: Dictionary[int, float] = {}
	await _keep_jumping(crowd, 24, roundi(WANDERS * TICKS), highest, turn)
	_assert_none_up(crowd, highest, "wandering")


## A player at `at` (x and z) facing `bearing`, who goes through the others.
func _one_of_many(at: Vector2, bearing: float) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.position = Vector3(at.x, 0.5, at.y)
	player.rotation.y = -bearing - PI * 0.5
	add_child_autofree(player)
	player.collision_layer = 0
	return player


## Forward held and jump pressed every `every` ticks. Notes in `highest` how
## high up each of `players`, by their index, ever stood while inside or on the
## walls.
func _keep_jumping(
	players: Array[Player], every: int, ticks: int, highest: Dictionary[int, float], before_tick: Callable
) -> void:
	await wait_physics_frames(SETTLE)
	Input.action_press(&"move_forward")
	for tick: int in ticks:
		if before_tick.is_valid():
			before_tick.call(tick)
		if tick % every == 0:
			Input.action_press(&"jump")
		elif tick % every == 4:
			Input.action_release(&"jump")
		await get_tree().physics_frame
		for index: int in players.size():
			var at: Vector3 = players[index].global_position
			if INSIDE.grow(BYRE_WALL).has_point(Vector2(at.x, at.z)) and at.y > highest.get(index, 0.0):
				highest[index] = at.y
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")


func _assert_none_up(players: Array[Player], highest: Dictionary[int, float], how: String) -> void:
	var up: PackedStringArray = []
	var most: float = 0.0
	for index: int in highest:
		most = maxf(most, highest[index])
		if highest[index] >= OUT_OF_REACH:
			up.append("%.2f m, now at %s" % [highest[index], players[index].global_position])
	assert_gt(most, 0.3, "they do jump")
	assert_eq(up, PackedStringArray(), how)
	for player: Player in players:
		player.free()
