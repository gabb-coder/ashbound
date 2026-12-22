extends GutTest
## What a monster remembers (PlayerMemory, PerceptionMemory), with no
## scene: awareness rising and falling, the spotted latch, losing sight,
## forgetting, and what it attends to first.

const EXACT: float = 0.0001
const ALIVE: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
const OTHER: int = 2
const THIRD: int = 3
const LOOK_GAP: float = 0.1
const HERE: Vector3 = Vector3(600.0, 0.0, -600.0)

var _settings: PerceptionSettings


func before_each() -> void:
	_settings = MonsterFixtures.ashmaw().perception


func test_awareness_rises_while_seen_and_stops_at_spotted() -> void:
	var memory: PlayerMemory = PlayerMemory.new(OTHER, _settings)
	memory.see(HERE, Vector3.ZERO, 0.0, ALIVE, 0.3, 1.0)
	assert_almost_eq(memory.awareness, 0.3, EXACT)
	assert_false(memory.is_suspicious())
	memory.see(HERE, Vector3.ZERO, 0.0, ALIVE, 0.1, 1.1)
	assert_true(memory.is_suspicious(), "0.35 and over")
	assert_false(memory.spotted)
	memory.see(HERE, Vector3.ZERO, 0.0, ALIVE, 0.9, 1.2)
	assert_true(memory.spotted)
	assert_eq(memory.awareness, 1.0, "held at spotted")
	assert_almost_eq(memory.spotted_at, 1.2, EXACT)


func test_unspotted_awareness_falls_while_unseen() -> void:
	var memory: PlayerMemory = PlayerMemory.new(OTHER, _settings)
	memory.see(HERE, Vector3.ZERO, 0.0, ALIVE, 0.5, 0.0)
	memory.miss(LOOK_GAP, 0.1)
	assert_false(memory.visible)
	assert_almost_eq(memory.awareness, 0.5 - 0.25 * LOOK_GAP, EXACT)
	for look: int in 30:
		memory.miss(LOOK_GAP, 0.2 + look * LOOK_GAP)
	assert_eq(memory.awareness, 0.0, "never below nothing")


func test_a_spotted_player_stays_spotted_until_lost_for_3_s() -> void:
	var memory: PlayerMemory = PlayerMemory.new(OTHER, _settings)
	memory.see(HERE, Vector3.ZERO, 0.0, ALIVE, 1.0, 10.0)
	memory.miss(LOOK_GAP, 12.9)
	assert_true(memory.spotted, "2.9 s out of sight")
	assert_eq(memory.awareness, 1.0, "not falling yet")
	assert_false(memory.has_lost_sight(12.9))
	memory.miss(LOOK_GAP, 13.1)
	assert_true(memory.has_lost_sight(13.1))
	assert_false(memory.spotted, "lost after 3 s")
	assert_almost_eq(memory.awareness, 1.0 - 0.25 * LOOK_GAP, EXACT, "and now falling")
	memory.see(HERE, Vector3.ZERO, 0.0, ALIVE, 0.05, 13.2)
	assert_false(memory.has_lost_sight(13.2), "seen again")


func test_seen_again_in_time_it_stays_spotted() -> void:
	var memory: PlayerMemory = PlayerMemory.new(OTHER, _settings)
	memory.see(HERE, Vector3.ZERO, 0.0, ALIVE, 1.0, 10.0)
	memory.miss(LOOK_GAP, 12.0)
	memory.see(HERE, Vector3.ZERO, 0.0, ALIVE, 0.0, 12.5)
	memory.miss(LOOK_GAP, 15.0)
	assert_true(memory.spotted, "out of sight 2.5 s since it was seen again")
	assert_almost_eq(memory.spotted_at, 10.0, EXACT, "spotted once")


func test_a_memory_expires_12_s_after_the_player_was_seen() -> void:
	var memory: PlayerMemory = PlayerMemory.new(OTHER, _settings)
	assert_eq(memory.unseen_for(5.0), INF, "never seen")
	memory.see(HERE, Vector3.ZERO, 0.0, ALIVE, 0.2, 10.0)
	assert_false(memory.is_expired(30.0), "in sight")
	memory.miss(LOOK_GAP, 10.1)
	assert_almost_eq(memory.unseen_for(21.0), 11.0, EXACT)
	assert_false(memory.is_expired(22.0))
	assert_true(memory.is_expired(22.01))


func test_while_in_sight_it_carries_the_player_on_for_at_most_one_look() -> void:
	var memory: PlayerMemory = PlayerMemory.new(OTHER, _settings)
	var velocity: Vector3 = Vector3(4.0, -1.0, 0.0)
	memory.see(HERE, velocity, 0.5, ALIVE, 0.2, 10.0)
	assert_eq(memory.seen_velocity, velocity)
	assert_almost_eq(memory.seen_yaw, 0.5, EXACT)
	var half_a_look: Vector3 = HERE + Vector3(0.2, 0.0, 0.0)
	var one_look: Vector3 = HERE + Vector3(0.4, 0.0, 0.0)
	var carried: Vector3 = memory.position_at(10.05)
	assert_almost_eq(carried.distance_to(half_a_look), 0.0, EXACT, "on the ground")
	assert_almost_eq(memory.position_at(11.0).distance_to(one_look), 0.0, EXACT, "a look at most")
	memory.miss(LOOK_GAP, 10.1)
	assert_eq(memory.position_at(11.0), HERE, "out of sight: where last seen")


func test_focus_runs_spotted_threat_hit_call_presence() -> void:
	var memory: PerceptionMemory = PerceptionMemory.new(_settings)
	assert_null(memory.focus(HERE, 0.0))
	var order: Array[Percept.Kind] = [
		Percept.Kind.PRESENCE, Percept.Kind.CALL, Percept.Kind.HIT, Percept.Kind.THREAT,
	]
	for index: int in order.size():
		memory.add(Percept.new(order[index], HERE + Vector3(index, 0.0, 0.0), 1.0, 0.5))
		assert_eq(memory.focus(HERE, 1.0).kind, order[index], "outranks what came before")
	memory.add(Percept.new(Percept.Kind.PRESENCE, HERE, 2.0, 0.4))
	assert_eq(memory.focus(HERE, 2.0).kind, Percept.Kind.THREAT, "a newer sound of less weight")
	memory.saw(OTHER, HERE + Vector3(9.0, 0.0, 0.0), Vector3.ZERO, 0.0, ALIVE, 1.0, 2.0)
	var focus: Percept = memory.focus(HERE, 2.0)
	assert_eq(focus.kind, Percept.Kind.SIGHT, "a spotted player first")
	assert_eq(focus.peer_id, OTHER)
	assert_eq(focus.position, HERE + Vector3(9.0, 0.0, 0.0))
	assert_eq(focus.certainty, Percept.SEEN_CERTAINTY)


func test_of_the_spotted_one_in_sight_comes_first_then_the_nearest() -> void:
	var far: Vector3 = HERE + Vector3(9.0, 0.0, 0.0)
	var near: Vector3 = HERE + Vector3(4.0, 0.0, 0.0)
	var memory: PerceptionMemory = PerceptionMemory.new(_settings)
	memory.saw(OTHER, far, Vector3.ZERO, 0.0, ALIVE, 1.0, 1.0)
	memory.saw(THIRD, near, Vector3.ZERO, 0.0, ALIVE, 1.0, 1.0)
	assert_eq(memory.focus(HERE, 1.0).peer_id, THIRD, "the nearer")
	# The nearer remembered first, then out of sight: the one in sight wins.
	memory = PerceptionMemory.new(_settings)
	memory.saw(THIRD, near, Vector3.ZERO, 0.0, ALIVE, 1.0, 1.0)
	memory.saw(OTHER, far, Vector3.ZERO, 0.0, ALIVE, 1.0, 1.0)
	memory.missed_all_but([OTHER] as Array[int], LOOK_GAP, 1.1)
	assert_eq(memory.focus(HERE, 1.1).peer_id, OTHER, "the one in sight")
	assert_eq(memory.spotted(), [OTHER, THIRD] as Array[int], "both still spotted")


func test_new_percepts_are_taken_once_the_most_pressing_first() -> void:
	var memory: PerceptionMemory = PerceptionMemory.new(_settings)
	memory.add(Percept.new(Percept.Kind.PRESENCE, HERE, 1.0, 0.4))
	memory.add(Percept.new(Percept.Kind.THREAT, HERE, 1.0, 0.8))
	memory.add(Percept.new(Percept.Kind.PRESENCE, HERE, 1.5, 0.4))
	memory.add(Percept.new(Percept.Kind.CALL, HERE, 1.2, 0.6))
	var taken: Array[Percept] = memory.take_new()
	var kinds: Array[Percept.Kind] = []
	for percept: Percept in taken:
		kinds.append(percept.kind)
	assert_eq(kinds, [
		Percept.Kind.THREAT, Percept.Kind.CALL, Percept.Kind.PRESENCE, Percept.Kind.PRESENCE,
	] as Array[Percept.Kind])
	assert_almost_eq(taken[2].time, 1.5, EXACT, "the newer presence first")
	assert_true(memory.take_new().is_empty(), "taken once")
	assert_eq(memory.latest(Percept.Kind.PRESENCE).time, 1.5, "remembered still")


func test_sounds_and_hits_are_forgotten_after_12_s_and_on_request() -> void:
	var memory: PerceptionMemory = PerceptionMemory.new(_settings)
	memory.add(Percept.new(Percept.Kind.THREAT, HERE, 1.0, 0.8))
	memory.add(Percept.new(Percept.Kind.CALL, HERE, 5.0, 0.6))
	memory.expire(13.5)
	assert_null(memory.latest(Percept.Kind.THREAT), "12.5 s old")
	assert_not_null(memory.latest(Percept.Kind.CALL))
	memory.clear_percepts()
	assert_null(memory.focus(HERE, 13.5))


func test_players_are_forgotten_when_they_expire_or_leave() -> void:
	var memory: PerceptionMemory = PerceptionMemory.new(_settings)
	memory.saw(OTHER, HERE, Vector3.ZERO, 0.0, ALIVE, 0.2, 1.0)
	memory.saw(THIRD, HERE, Vector3.ZERO, 0.0, ALIVE, 0.2, 1.0)
	memory.missed_all_but([] as Array[int], LOOK_GAP, 1.1)
	memory.expire(12.9)
	assert_eq(memory.players().size(), 2)
	memory.expire(13.1)
	assert_true(memory.players().is_empty(), "12 s unseen")
	memory.saw(OTHER, HERE, Vector3.ZERO, 0.0, ALIVE, 0.2, 20.0)
	memory.forget(OTHER)
	assert_null(memory.get_player(OTHER))
	memory.forget(THIRD)
