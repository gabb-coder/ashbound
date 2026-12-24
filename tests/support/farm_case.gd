class_name FarmCase
extends StreamingCase
## Shared by the tests of animals at a place away from the arena: the test
## farm on the real ground of its world, 800 m out, with that ground streamed
## round it, and its own MonsterPacks ("the farm's") on its prepared map: blind
## fetchers with three dens in the yard. The arena's MonsterPacks is there
## too, with nothing to walk on. Players are drawn by the test.

const MAP: SiteNav = preload("res://tests/support/test_farm_nav.res")
const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const DEN_GROUP: StringName = &"test_farm_dens"
const DENS: Array[Vector2] = [Vector2(-10, -4), Vector2(-3, -9), Vector2(3, -2)]
const Id = MonsterStateId.Id
const HOST: int = NetManager.HOST_PEER_ID
const FAST: int = 4

## What lives at the farm: the game's own, shared by every one of them.
var kind: MonsterArchetype = preload("res://src/enemies/archetypes/fetcher_blind.tres")
var arena: MonsterPacks
var farm: MonsterPacks
var level: TestFarm
## Every state each monster entered, by id: [state, param, aux].
var entered: Dictionary[int, Array] = {}


func before_each() -> void:
	super()
	entered = {}
	Combat.player_health.reset()
	GameState.set_player_position(HOST, TestFarm.middle())
	move_origin(TestFarm.middle())
	stream()
	settle()
	level = TestFarm.new()
	add_child(level)
	level.global_position = WorldOrigin.to_local(TestFarm.middle())
	level.add_child(OriginShiftFollower.new())
	for index: int in DENS.size():
		var den: Marker3D = Marker3D.new()
		den.name = "Den%d" % index
		level.add_child(den)
		den.global_position = WorldOrigin.to_local(TestFarm.ground_at(DENS[index]))
		den.add_to_group(DEN_GROUP)
	arena = MonsterPacks.new()
	arena.automatic = false
	add_child(arena)
	farm = MonsterPacks.new()
	farm.name = "Farm"
	farm.archetype = kind
	farm.automatic = false
	farm.den_group = DEN_GROUP
	farm.site_nav = MAP
	farm.bake_delay_seconds = 0.0
	add_child(farm)
	for frame: int in 60:
		if farm.baker.is_ready():
			break
		await get_tree().physics_frame
	assert_true(farm.baker.is_ready(), "the farm's ground is there")


func after_each() -> void:
	set_fast(false)
	# One may have been freed by the test, which a typed list would not take.
	for node: Variant in [farm, arena, level]:
		if is_instance_valid(node):
			(node as Node).free()
	Combat.player_health.reset()
	super()


## The local origin to `at` (canonical), as when the local player goes there.
func move_origin(at: Vector3) -> void:
	WorldOrigin.update_origin(WorldOrigin.to_local(at))


## Physics runs FAST times faster than the clock, with ticks of the usual
## length.
func set_fast(fast: bool) -> void:
	Engine.time_scale = FAST if fast else 1
	Engine.physics_ticks_per_second = 60 * (FAST if fast else 1)
	if not fast:
		Combat.lag_compensation._clock.reset()


## A blind fetcher at `offset` (x, z) from the farm's middle, facing `yaw`,
## of den `den`.
func blind(offset: Vector2, yaw: float = 0.0, den: int = 0, number: int = 0) -> Monster:
	var monster: Monster = farm.spawn_here(den, TestFarm.ground_at(offset), yaw, number)
	var id: int = monster.get_target_id()
	entered[id] = []
	monster.state_entered.connect(
		func(state: int, _at: float, param: Vector3, aux: int, _late: float) -> void:
			entered[id].append([state, param, aux]))
	return monster


## Peer `peer`'s player standing at `offset`, drawn by the test.
func person(offset: Vector2, peer: int = HOST) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.set_multiplayer_authority(peer)
	add_child_autofree(player)
	player.set_process(false)
	player.set_physics_process(false)
	put(player, offset)
	return player


func put(player: Player, offset: Vector2) -> void:
	player.global_position = WorldOrigin.to_local(TestFarm.ground_at(offset))


## A sound called `id`, heard `radius` m off by a player, at `offset`.
func sound(id: StringName, radius: float, offset: Vector2, height: float = 0.3) -> void:
	var made: SoundSet = SoundSet.new()
	made.id = id
	made.hearing_radius = radius
	Sounds.make(made, TestFarm.ground_at(offset) + Vector3.UP * height)


func states_of(monster: Monster) -> Array:
	return entered[monster.get_target_id()].map(func(entry: Array) -> int: return entry[0])


func offset_of(monster: Monster) -> Vector2:
	var at: Vector3 = monster.get_world_position()
	return Vector2(at.x, at.z) - TestFarm.AT


## Waits until `done` (-> bool) holds, at most `seconds` of physics.
func until(done: Callable, seconds: float) -> bool:
	for tick: int in roundi(seconds * 60.0):
		if done.call():
			return true
		await get_tree().physics_frame
	return done.call()


func pass_time(seconds: float) -> void:
	for tick: int in roundi(seconds * 60.0):
		await get_tree().physics_frame
