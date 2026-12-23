extends EnemySyncCase
## What the story adds to a monster on the wire, across a real ENet
## connection: which animal it is, the health it starts with, and that it
## has given up, told to a peer that is there, one still loading and one that
## joins late.

const STORY_PORT: int = 47826
const FETCHER: StringName = &"fetcher"
const NUMBER: int = 5
const SHARE: float = 0.75
const YIELD: int = MonsterStateId.Id.YIELD
const LYING: int = MonsterStateId.YIELD_LYING
## Long enough for the client's clock, its view delay and a first pose, ticks.
const DRAW_TICKS: int = 150
const LONG_AGO: float = 30.0


func _port() -> int:
	return STORY_PORT


func _spawn_hurt() -> Monster:
	var full: float = MonsterPacks.FETCHER.max_health
	return Combat.enemies.spawn(FETCHER, DEN, MOVER_AT, MOVER_YAW, NUMBER, full * SHARE)


func test_an_animal_keeps_its_number_and_the_health_it_came_with() -> void:
	var monster: Monster = _spawn_hurt()
	var id: int = monster.get_target_id()
	var full: float = monster.archetype.max_health
	assert_eq(monster.roster_number, NUMBER)
	assert_almost_eq(monster.damageable.health, full * SHARE, EXACT)
	assert_eq(monster.damageable.max_health, full, "hurt, not smaller")
	assert_true(await _until(func() -> bool: return _client_sync._held.has(id)), "told")
	var held: HeldSpawn = _client_sync._held[id]
	assert_eq([held.kind, held.roster_number], [FETCHER, NUMBER])
	assert_almost_eq(held.health, full * SHARE, EXACT)
	Combat.enemies.set_health(monster, full)
	assert_eq(monster.damageable.health, full, "healed without a hit")
	assert_true(await _until(func() -> bool: return is_equal_approx(held.health, full)), "there too")


func test_an_ordinary_monster_is_nobody_and_whole() -> void:
	var monster: Monster = Combat.enemies.spawn(ASHMAW, DEN, MOVER_AT, MOVER_YAW)
	assert_eq(monster.roster_number, 0)
	assert_eq(monster.damageable.health, monster.archetype.max_health)
	var id: int = monster.get_target_id()
	assert_true(await _until(func() -> bool: return _client_sync._held.has(id)))
	assert_eq(_client_sync._held[id].roster_number, 0)


func test_a_late_joiner_learns_which_it_is_and_that_it_lies_beaten() -> void:
	var monster: Monster = _spawn_hurt()
	monster.set_state(YIELD, Vector3.ZERO, LYING)
	var late: Node = await _join("ClientPeer2")
	var late_sync: EnemySync = late.get_node("Combat/Enemies")
	var id: int = monster.get_target_id()
	assert_true(await _until(func() -> bool: return late_sync._held.has(id)), "sent")
	var held: HeldSpawn = late_sync._held[id]
	assert_eq(held.roster_number, NUMBER)
	var told: MonsterStateQueue.Entry = held.states.take_due(INF)[0]
	assert_eq([told.state, told.aux], [YIELD, LYING])


func test_a_copy_has_the_number_and_gives_up_once_it_is_seen_to() -> void:
	_register_client_packs()
	var now: float = NetManager.session_time()
	_send_copy(COPY_ID, 90.0, YIELD, now - LONG_AGO, NUMBER)
	assert_true(await _until(func() -> bool: return _client_sync.get_monster(COPY_ID) != null))
	var copy: Monster = _client_sync.get_monster(COPY_ID)
	assert_eq(copy.roster_number, NUMBER)
	Combat.enemies._set_health.rpc_id(_client_id(), COPY_ID, 100.0)
	assert_true(await _until(func() -> bool: return copy.damageable.health == 100.0), "healed")
	assert_false(copy.has_given_up(), "not before it is drawn")
	watch_signals(copy)
	_host_mover(COPY_ID)
	_sync_client_clock()
	assert_true(await _until(func() -> bool: return copy.visible, DRAW_TICKS), "drawn")
	assert_true(copy.has_given_up())
	assert_signal_emit_count(copy, "gave_up", 1)
	var stagger: int = MonsterStateId.Id.STAGGER
	var hunt: int = MonsterStateId.Id.INVESTIGATE
	var rising: int = MonsterStateId.YIELD_RISING
	for step: Array in [
		[stagger, 0, true], [YIELD, 0, true], [hunt, 0, false], [YIELD, LYING, true],
		[YIELD, rising, false],
	]:
		var at: float = NetManager.session_time()
		var sent: Array = [step[0], at, Vector3.ZERO, step[1]]
		Combat.enemies._set_state.rpc_id.callv([_client_id(), COPY_ID] + sent)
		var entered: Callable = func() -> bool:
			return copy.state == step[0] and copy.state_aux == step[1]
		assert_true(await _until(entered, DRAW_TICKS))
		assert_eq(copy.has_given_up(), step[2], "in state %d, aux %d" % [step[0], step[1]])


func test_a_spawn_with_a_number_that_cannot_be_is_passed_over() -> void:
	_register_client_packs()
	var now: float = NetManager.session_time()
	_send_copy(COPY_ID, 90.0, YIELD, now, -4)
	_send_copy(COPY_ID + 1, 90.0, YIELD, now, NUMBER)
	assert_true(await _until(
		func() -> bool: return _client_sync.get_monster(COPY_ID + 1) != null))
	assert_null(_client_sync.get_monster(COPY_ID))
