class_name StoryPacksCase
extends MonsterPacksCase
## Shared by the tests of the story's animals: the real sandbox, its ground
## baked, in the story; a StoryPacks whose word on each animal is kept here
## instead of in the story's state; and players drawn by the test.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
## The real vents, canonical.
const VENT_TWO: Vector3 = Vector3(-7.0, 0.0, -20.0)
const VENT_FIVE: Vector3 = Vector3(1.0, 0.0, 11.0)
const VENT_SIX: Vector3 = Vector3(-20.0, 0.0, -38.0)
const ARCH_THREE: PackedInt32Array = [1, 2, 3]
const EAST_THREE: PackedInt32Array = [4, 5, 6]
const YIELD: int = MonsterStateId.Id.YIELD
const LYING: int = MonsterStateId.YIELD_LYING
const RISING: int = MonsterStateId.YIELD_RISING
const INVESTIGATE: int = MonsterStateId.Id.INVESTIGATE
const HOST: int = 1

var story: StoryPacks
var container: MonsterPacks
## What became of each animal, by number, and every word of it in order.
var status: Dictionary[int, StringName] = {}
var told: Array[Array] = []


func before_each() -> void:
	super.before_each()
	status = {}
	told = []
	Combat.player_health.reset()
	GameState.world_kind = GameState.WorldKind.STORY


func after_each() -> void:
	GameState.world_kind = GameState.WorldKind.FREE
	Combat.player_health.reset()
	super.after_each()


## The baked yard with a StoryPacks in it.
func _yard() -> void:
	container = _packs()
	story = StoryPacks.new()
	story.report = func(number: int, what: StringName) -> void:
		status[number] = what
		told.append([number, what])
	story.status_of = func(number: int) -> StringName: return status.get(number, &"unmet")
	add_child_autofree(story)
	assert_true(await _until_baked(container), "baked")


## Peer `peer`'s player standing at `at` (canonical), drawn by the test.
func _player(peer: int, at: Vector3) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	player.set_multiplayer_authority(peer)
	add_child_autofree(player)
	player.set_process(false)
	player.set_physics_process(false)
	player.global_position = WorldOrigin.to_local(at)
	return player


## Waits until nobody is still to come.
func _until_all_came() -> void:
	for tick: int in _ticks(2.0):
		if story.waiting_count() == 0:
			return
		await wait_physics_frames(1)


## Has `monster` give up and lie down where it is.
func _lay_down(monster: Monster) -> void:
	monster.set_state(YIELD, Vector3.ZERO, LYING)


func _set_dead(peer: int) -> void:
	var ends_at: float = NetManager.session_time() + 1000.0
	Combat.player_health._roster.take_condition(
		peer, PlayerCondition.Kind.DEAD, 0.0, ends_at, true
	)
