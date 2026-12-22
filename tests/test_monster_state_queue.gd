extends GutTest
## A replica's waiting states: held until the view reaches their start,
## handed over in the order they start (ties in the order they came), and
## nothing that cannot be real is kept.

const ROAM: int = MonsterStateId.Id.ROAM
const HUNT: int = MonsterStateId.Id.HUNT
const WINDUP: int = MonsterStateId.Id.WINDUP
const STRIKE: int = MonsterStateId.Id.STRIKE
const LOCKED: Vector3 = Vector3(0.0, 0.0, -1.0)


func _states(entries: Array[MonsterStateQueue.Entry]) -> Array[int]:
	var states: Array[int] = []
	for entry: MonsterStateQueue.Entry in entries:
		states.append(entry.state)
	return states


func test_a_state_waits_until_the_view_reaches_its_start() -> void:
	var queue: MonsterStateQueue = MonsterStateQueue.new()
	queue.push(WINDUP, 10.0, Vector3.ZERO, MonsterFixtures.LUNGE)
	assert_eq(queue.take_due(9.99).size(), 0, "not yet")
	assert_eq(queue.size(), 1)
	var due: Array[MonsterStateQueue.Entry] = queue.take_due(10.0)
	assert_eq(due.size(), 1, "at its start")
	assert_eq(due[0].state, WINDUP)
	assert_eq(due[0].started_at, 10.0)
	assert_eq(due[0].aux, MonsterFixtures.LUNGE)
	assert_eq(queue.size(), 0, "handed over once")


func test_states_come_out_in_the_order_they_start() -> void:
	var queue: MonsterStateQueue = MonsterStateQueue.new()
	queue.push(STRIKE, 11.0, LOCKED, MonsterFixtures.LUNGE)
	queue.push(HUNT, 9.0, Vector3.ZERO, 0)
	queue.push(WINDUP, 10.0, Vector3.ZERO, MonsterFixtures.LUNGE)
	assert_eq(_states(queue.take_due(10.5)), [HUNT, WINDUP])
	var strike: Array[MonsterStateQueue.Entry] = queue.take_due(12.0)
	assert_eq(_states(strike), [STRIKE])
	assert_eq(strike[0].param, LOCKED, "its param with it")


func test_states_that_start_together_keep_the_order_they_came() -> void:
	var queue: MonsterStateQueue = MonsterStateQueue.new()
	queue.push(HUNT, 5.0, Vector3.ZERO, 0)
	queue.push(WINDUP, 5.0, Vector3.ZERO, MonsterFixtures.RAKE)
	queue.push(ROAM, 4.0, Vector3.ZERO, 0)
	assert_eq(_states(queue.take_due(5.0)), [ROAM, HUNT, WINDUP])


func test_a_late_state_comes_out_at_once() -> void:
	var queue: MonsterStateQueue = MonsterStateQueue.new()
	queue.push(HUNT, 3.0, Vector3.ZERO, 0)
	var due: Array[MonsterStateQueue.Entry] = queue.take_due(3.4)
	assert_eq(due.size(), 1)
	assert_almost_eq(3.4 - due[0].started_at, 0.4, 0.000001, "late by the view less its start")


func test_impossible_numbers_are_dropped() -> void:
	var queue: MonsterStateQueue = MonsterStateQueue.new()
	queue.push(HUNT, NAN, Vector3.ZERO, 0)
	queue.push(HUNT, INF, Vector3.ZERO, 0)
	queue.push(STRIKE, 1.0, Vector3(NAN, 0.0, 0.0), 0)
	queue.push(STRIKE, 1.0, Vector3(0.0, INF, 0.0), 0)
	assert_eq(queue.size(), 0)


func test_clear_drops_every_waiting_state() -> void:
	var queue: MonsterStateQueue = MonsterStateQueue.new()
	queue.push(HUNT, 1.0, Vector3.ZERO, 0)
	queue.push(WINDUP, 2.0, Vector3.ZERO, 0)
	queue.clear()
	assert_eq(queue.size(), 0)
	assert_eq(queue.take_due(INF).size(), 0)
