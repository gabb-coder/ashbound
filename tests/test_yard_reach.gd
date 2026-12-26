extends YardCase
## There is no spot in the yard where a player is safe from the animals: not
## on a wall or a roof, whatever he climbs on the way, and not in a gap too
## narrow for them. First by looking at every top and every bit of ground near
## a solid (YardReach), then with the real player and nothing but the keys.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const GRID: float = 0.5
const TICKS: int = 60
## Physics runs so many times faster than the clock, with ticks of the usual
## length.
const HASTE: int = 8
const SETTLE: int = 20
const ACTIONS: Array[StringName] = [&"move_forward", &"sprint", &"jump"]
## What of the level's own blocks somebody gets up on from the ground.
const COURSE: PackedStringArray = [
	"Curb", "StepLow", "StepMid", "Ramp", "PlankBarrier", "SteelPlate", "FallenSlab",
]
## Those on the course who jump at the next step up: how far from one end of the
## step to the other, m, how many of them, and how often they jump, ticks.
const STEP_ROW: float = 2.6
const STEPPERS: int = 9
const STEP_JUMPS: Array[int] = [8, 11, 14, 18, 24]
## Those who wander about jumping, one round every so many solids, for how
## long, s; and how often each turns and jumps, ticks.
const WANDERS: float = 45.0
const WANDERERS: int = 60
const TURNS_EVERY: int = 70
const JUMPS_EVERY: int = 24
## He turns back once he is so far from where he began, m.
const STRAYS: float = 14.0


func after_each() -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = TICKS
	# Its stamps ran ahead of the clock, and never go back by themselves.
	Combat.lag_compensation._clock.reset()
	for action: StringName in ACTIONS:
		Input.action_release(action)


func test_no_top_is_a_perch() -> void:
	var reach: YardReach = YardReach.new(self)
	var tops: Array[YardReach.Top] = reach.reachable_tops()
	assert_gt(tops.size(), 40, "there is a lot to climb on")
	assert_eq(reach.safe_perches(), PackedStringArray())


## The level's own blocks: the course and the fallen slab are climbed, and
## wherever one stands on them an animal gets at him.
func test_no_block_of_the_level_is_a_perch() -> void:
	var reach: YardReach = YardReach.new(self)
	var blocks: PackedStringArray = reach.block_names()
	var climbed: PackedStringArray = PackedStringArray()
	for top: YardReach.Top in reach.reachable_tops():
		if not blocks.has(top.name):
			continue
		climbed.append(top.name)
		var safe: int = 0
		for spot: Vector3 in top.spots:
			safe += 0 if reach.is_threatened(spot) else 1
		assert_eq(safe, 0, "%s, by way of %s: safe spots of %d" % [top.name, top.by, top.spots.size()])
	for block: String in COURSE:
		assert_has(climbed, block, "it is climbed")


## From the middle step at the high one and back over the low one, however he
## times his jumps.
func test_nobody_gets_from_the_middle_step_out_of_their_reach() -> void:
	var middle: CSGBox3D = level.get_node("StepMid")
	var top: Vector3 = middle.global_position + Vector3.UP * middle.size.y * 0.5
	var row: Array[Player] = []
	for index: int in STEPPERS:
		var across: float = STEP_ROW * (float(index) / (STEPPERS - 1) - 0.5)
		for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT]:
			row.append(_player(top + Vector3(-way.x, 0.05, across), way))
	_make_haste()
	for every: int in STEP_JUMPS:
		var starts: PackedVector3Array = PackedVector3Array()
		for player: Player in row:
			starts.append(player.global_position)
		await _keep_jumping(row, every, 3 * TICKS, Callable())
		for index: int in row.size():
			row[index].global_position = starts[index]
			row[index].velocity = Vector3.ZERO


func test_no_bit_of_ground_is_shut_to_them_and_open_to_him() -> void:
	assert_eq(YardReach.new(self).safe_ground(GRID), PackedVector3Array())


## Along the top of every broken wall and at the whole one beside it, jumping
## all the way.
func test_nobody_gets_from_a_broken_wall_onto_a_whole_one() -> void:
	var climbers: Array[Player] = []
	for solid: ScenerySolid in solids():
		var length: Vector3 = solid.at.basis.x * solid.half.x
		var is_broken_wall: bool = solid.half.x > 2.0 and solid.half.z < 0.4 and (
			absf(span(solid).y - 0.9) < 0.05
		)
		if not is_broken_wall:
			continue
		for way: float in [-1.0, 1.0]:
			var from: Vector3 = solid.at.origin - length * way * 0.8 + Vector3.UP * 0.6
			climbers.append(_player(from, length * way))
	assert_gt(climbers.size(), 10)
	_make_haste()
	for every: int in [14, 20, 27]:
		var starts: PackedVector3Array = PackedVector3Array()
		for climber: Player in climbers:
			starts.append(climber.global_position)
		await _keep_jumping(climbers, every, 5 * TICKS, Callable())
		for index: int in climbers.size():
			climbers[index].global_position = starts[index]
			climbers[index].velocity = Vector3.ZERO


func test_nobody_who_wanders_about_jumping_gets_out_of_their_reach() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var crowd: Array[Player] = []
	var all: Array[ScenerySolid] = solids().filter(
		# Out beyond that the test has no ground, and whoever falls takes the
		# origin along.
		func(solid: ScenerySolid) -> bool:
			return span(solid).y < 2.0 and YardReach.is_walked(solid.at.origin)
	)
	for index: int in WANDERERS:
		var by: ScenerySolid = all[index * all.size() / WANDERERS]
		var at: Vector3 = Vector3(by.at.origin.x, span(by).y + 0.1, by.at.origin.z)
		crowd.append(_player(at, Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)))
	var starts: PackedVector3Array = PackedVector3Array()
	for player: Player in crowd:
		starts.append(player.global_position)
	var turn: Callable = func(tick: int) -> void:
		for index: int in crowd.size():
			if (tick + index * 7) % TURNS_EVERY == 0:
				var back: Vector3 = starts[index] - crowd[index].global_position
				var yaw: float = rng.randf() * TAU
				crowd[index].rotation.y = yaw if back.length() < STRAYS else atan2(-back.x, -back.z)
	_make_haste()
	Input.action_press(&"sprint")
	await _keep_jumping(crowd, JUMPS_EVERY, roundi(WANDERS * TICKS), turn)


func _make_haste() -> void:
	Engine.physics_ticks_per_second = TICKS * HASTE
	Engine.time_scale = HASTE


## A player with his feet at `at` facing `way`, who goes through the others.
func _player(at: Vector3, way: Vector3) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.position = at
	player.rotation.y = atan2(-way.x, -way.z)
	add_child_autofree(player)
	player.collision_layer = 0
	return player


## Forward held and jump pressed every `every` ticks. Wherever one of
## `players` stands, an animal gets at him.
func _keep_jumping(players: Array[Player], every: int, ticks: int, before_tick: Callable) -> void:
	var reach: YardReach = YardReach.new(self)
	await wait_physics_frames(SETTLE)
	Input.action_press(&"move_forward")
	var safe: PackedStringArray = PackedStringArray()
	var highest: float = 0.0
	for tick: int in ticks:
		if before_tick.is_valid():
			before_tick.call(tick)
		if tick % every == 0:
			Input.action_press(&"jump")
		elif tick % every == 4:
			Input.action_release(&"jump")
		await get_tree().physics_frame
		for player: Player in players:
			var at: Vector3 = player.global_position
			if player.is_on_floor():
				highest = maxf(highest, at.y)
				var is_up: bool = at.y > OUT_OF_REACH and YardReach.is_walked(at)
				if is_up and not reach.is_threatened(at):
					safe.append("%s" % at)
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	assert_gt(highest, 0.8, "they do get up on things")
	assert_eq(safe, PackedStringArray(), "every %d ticks" % every)
