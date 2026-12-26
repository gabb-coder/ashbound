class_name AcreCase
extends StreamingCase
## Shared by the tests of Cold Acre's animals: the farm's solids, its fields
## and farm_animals.tscn where they stand in the story's valley, with that ground
## streamed round them. What becomes of the animals is noted here and not in
## the story's state. Offsets are (x, z) in the farm's own frame, m.

const SOLIDS: PackedScene = preload("res://src/world/story/cold_acre_solids.tscn")
const FIELDS: PackedScene = preload("res://src/world/story/cold_acre_fields.tscn")
const ANIMALS: PackedScene = preload("res://src/world/story/farm_animals.tscn")
const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const SITES: SiteLayout = preload("res://src/world/sites/story_sites.tres")
const KIND: MonsterArchetype = preload("res://src/enemies/archetypes/fetcher_blind.tres")
const NUMBERS: PackedInt32Array = [7, 8, 9]
const SPOTS: Array[Vector2] = [Vector2(-15.5, -12.5), Vector2(-3, -12), Vector2(-11.5, 7.5)]
const BARN: Vector2 = Vector2(-2, 28)
const BARN_HALF: Vector2 = Vector2(7, 4.5)
const WATER: Vector2 = Vector2(-33, -14)
const WATER_HALF: Vector2 = Vector2(2.5, 1.5)
const LEDGE: Vector2 = Vector2(75, -5)
const MIDDLE: Vector3 = Vector3(-620, 14, -600)
const Id = MonsterStateId.Id
const FAST: int = 4

var level: Node3D
var farm: MonsterPacks
var animals: StoryPacks
var standing: StoryStandingPack
var status: Dictionary[int, StringName] = {}

var _played: float = 0.0


func before_each() -> void:
	super()
	GameState.world_kind = GameState.WorldKind.STORY
	GameState.ground_seed = SITES.world_seed
	Combat.player_health.reset()
	Combat.lag_compensation._clock.reset()
	_played = NetManager.local_time()
	process_physics_priority = -100
	status = {}
	stream()
	_enter_farm(MIDDLE)
	for frame: int in 60:
		if farm.baker.is_ready():
			break
		await get_tree().physics_frame
	assert_true(farm.baker.is_ready(), "the farm's map is there")


func after_each() -> void:
	set_fast(false)
	if is_instance_valid(level):
		level.free()
	NetManager.clock.reset()
	Combat.player_health.reset()
	GameState.world_kind = GameState.WorldKind.FREE
	super()


## The session's clock goes with the ticks, however slow the computer is, so
## that what an animal does by the clock and by its legs stay in step.
func _physics_process(_delta: float) -> void:
	_played += 1.0 / 60.0
	var now: float = NetManager.local_time()
	NetManager.clock.reset()
	NetManager.clock.add_answer(now, _played, now)


## The farm, the local origin at `origin` (canonical) and the ground there
## made. The story's level does not start the animals: nor does this.
func _enter_farm(origin: Vector3) -> void:
	GameState.set_player_position(LOCAL, origin)
	WorldOrigin.update_origin(WorldOrigin.to_local(origin))
	settle()
	level = Node3D.new()
	add_child(level)
	level.global_position = WorldOrigin.to_local(Vector3.ZERO)
	level.add_child(OriginShiftFollower.new())
	var solids: Node3D = SOLIDS.instantiate()
	solids.position = MIDDLE
	level.add_child(solids)
	level.add_child(FIELDS.instantiate())
	var scene: Node3D = ANIMALS.instantiate()
	farm = scene.get_node(^"Farm")
	farm.bake_delay_seconds = 0.0
	animals = scene.get_node(^"Animals")
	animals.report = func(number: int, what: StringName) -> void: status[number] = what
	animals.status_of = func(number: int) -> StringName: return status.get(number, &"unmet")
	standing = scene.get_node(^"Standing")
	level.add_child(scene)


## Runs FAST times faster, with ticks of the usual length.
func set_fast(fast: bool) -> void:
	Engine.time_scale = FAST if fast else 1
	Engine.physics_ticks_per_second = 60 * (FAST if fast else 1)
	if not fast:
		Combat.lag_compensation._clock.reset()


## All three at their spots, whoever is about.
func all_stand() -> Array[Monster]:
	standing.start()
	standing.start_over()
	await until(func() -> bool: return not standing.is_starting_over(), 1.0)
	return here()


## Those that are there, in the order of their numbers.
func here() -> Array[Monster]:
	var found: Array[Monster] = []
	for number: int in NUMBERS:
		if animals.get_animal(number) != null:
			found.append(animals.get_animal(number))
	return found


func ground_at(offset: Vector2) -> Vector3:
	var at: Vector3 = MIDDLE + Vector3(offset.x, 0.0, offset.y)
	return Vector3(at.x, manager.ground_height(at), at.z)


func offset_of(monster: Monster) -> Vector2:
	var at: Vector3 = monster.get_world_position() - MIDDLE
	return Vector2(at.x, at.z)


## Peer `peer`'s player standing at `offset`, drawn by the test.
func person(offset: Vector2, peer: int = LOCAL) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.set_multiplayer_authority(peer)
	add_child_autofree(player)
	player.set_process(false)
	player.set_physics_process(false)
	put(player, offset)
	return player


func put(player: Player, offset: Vector2) -> void:
	player.global_position = WorldOrigin.to_local(ground_at(offset))


## A sound of `set_`, at `offset` and `height` over the ground there.
func make(set_: SoundSet, offset: Vector2, height: float = 0.1, loudness: float = 1.0) -> void:
	Sounds.make(set_, ground_at(offset) + Vector3.UP * height, loudness)


func digging(pack: Array[Monster], aux: int = MonsterStateId.DIG_DIGGING) -> int:
	return pack.filter(func(monster: Monster) -> bool:
		return monster.state == Id.DIG and monster.state_aux == aux).size()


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
