extends GutTest
## MonsterRoster, offline: every enemy_spawned is matched by exactly one
## enemy_despawned, whichever way the monster goes, released or freed some
## other way.

const MONSTER_SCENE: PackedScene = preload("res://src/enemies/monster.tscn")
const STAND_AT: Vector3 = Vector3(0.0, 0.0, -20.0)
## How far apart the monsters made here stand, m.
const APART: Vector3 = Vector3(3.0, 0.0, 0.0)
## Network ids for monsters made here, clear of EnemySync's.
const FIRST_ID: int = 5 << 40

var _roster: MonsterRoster
var _made: int = 0


func before_each() -> void:
	WorldOrigin.reset()
	_roster = MonsterRoster.new()
	var packs: MonsterPacks = MonsterPacks.new()
	# A container of its own: it registers with an EnemySync nobody else has.
	var sync: EnemySync = EnemySync.new()
	sync.motion = Combat.motion
	sync.lag_compensation = Combat.lag_compensation
	add_child_autofree(sync)
	packs.sync = sync
	add_child_autofree(packs)
	_roster.container = packs
	watch_signals(EventBus)


func _add() -> Monster:
	var monster: Monster = MONSTER_SCENE.instantiate()
	_made += 1
	monster.prepare(FIRST_ID + _made, &"ashmaw", -1, false, Combat.enemies)
	_roster.add(monster, STAND_AT + APART * _made, 0.0)
	return monster


func test_a_monster_freed_some_other_way_is_said_to_go() -> void:
	var monster: Monster = _add()
	var id: int = monster.get_target_id()
	monster.free()
	assert_false(_roster.has(id), "forgotten")
	assert_signal_emit_count(EventBus, "enemy_despawned", 1)
	assert_signal_emitted_with_parameters(EventBus, "enemy_despawned", [id])


func test_a_released_monster_is_said_to_go_once() -> void:
	var monster: Monster = _add()
	var id: int = monster.get_target_id()
	_roster.release(id)
	assert_true(monster.is_queued_for_deletion())
	await wait_process_frames(2)
	assert_false(is_instance_valid(monster), "freed")
	assert_signal_emit_count(EventBus, "enemy_despawned", 1, "not again as it leaves the tree")
	_roster.release(id)
	assert_signal_emit_count(EventBus, "enemy_despawned", 1, "nor for one already gone")
