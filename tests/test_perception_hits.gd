extends SightCase
## What being hit tells a monster on the host (offline here), how long it
## keeps what it saw, that it sees whether a player is shielded (as its
## pack's tokens ask), and that it senses only as the host of its own living
## monster. Sight itself is in test_perception.gd.

const OTHER: int = 2
const THIRD: int = 3
const ALIVE: PlayerCondition.Kind = PlayerCondition.Kind.ALIVE
## A player's health while shielded, hp.
const FULL_HEALTH: float = 100.0
## Which way the round was going: from behind the monster, forwards, m.
const FROM_BEHIND: Vector3 = Vector3(0.3, 0.0, -1.0)
const DAMAGE: float = 10.0
const EXACT: float = 0.001
## Short memories, so a test can watch them run out, s.
const LOST_SIGHT_SECONDS: float = 0.4
const MEMORY_SECONDS: float = 1.0
## How long past each it may take to notice, s: a look's gap and a tick.
const NOTICE_SLACK: float = 0.12
## A port nothing listens on, so a client there stays connecting.
const NOBODY_PORT: int = 47806


func test_a_hit_is_taken_in_on_the_next_tick_as_a_bearing_percept() -> void:
	var monster: Monster = _monster()
	var perception: Perception = _perception(monster)
	await wait_physics_frames(SETTLE_FRAMES)
	var at: Vector3 = monster.get_world_position()
	var health: float = monster.damageable.health
	monster.damageable.take_hit(DAMAGE, &"throat", FROM_BEHIND * 2.0, health - DAMAGE)
	assert_true(perception.take_percepts().is_empty(), "nothing during the hit")
	assert_eq(perception.take_look_request(), Vector3.INF, "no turn during the hit")
	await wait_physics_frames(1)
	var percepts: Array[Percept] = perception.take_percepts()
	assert_eq(percepts.size(), 1)
	var hit: Percept = percepts[0]
	var bearing: Vector3 = at - FROM_BEHIND.normalized() * 15.0
	assert_eq(hit.kind, Percept.Kind.HIT)
	assert_almost_eq(hit.position.distance_to(bearing), 0.0, EXACT, "15 m back, canonical")
	assert_almost_eq(hit.certainty, 0.5, EXACT)
	assert_eq(hit.amount, DAMAGE)
	assert_eq(hit.zone, &"throat")
	assert_almost_eq(hit.direction.distance_to(FROM_BEHIND.normalized()), 0.0, EXACT)
	assert_almost_eq(perception.take_look_request().distance_to(bearing), 0.0, EXACT, "turn")
	assert_eq(perception.take_look_request(), Vector3.INF, "asked once")
	assert_eq(perception.focus().kind, Percept.Kind.HIT, "remembered")


func test_a_hit_alerts_players_it_can_see_along_the_bearing() -> void:
	var monster: Monster = _monster()
	var perception: Perception = _perception(monster)
	await wait_physics_frames(SETTLE_FRAMES)
	var back: Vector3 = -FROM_BEHIND.normalized()
	var eye: Vector3 = WorldOrigin.to_world(perception.head_position())
	var shooter: Vector3 = Vector3(eye.x, STAND_AT.y, eye.z) + back * 12.0
	var aside: Vector3 = Vector3(eye.x, STAND_AT.y, eye.z) + back.rotated(Vector3.UP, 0.7) * 12.0
	_player(OTHER, shooter)
	_player(THIRD, aside)
	await wait_physics_frames(_ticks(0.3))
	assert_null(perception.memory_of(OTHER), "behind it, unseen")
	var health: float = monster.damageable.health
	monster.damageable.take_hit(DAMAGE, &"body", FROM_BEHIND, health - DAMAGE)
	await wait_physics_frames(1)
	var memory: PlayerMemory = perception.memory_of(OTHER)
	assert_not_null(memory, "seen along the bearing")
	assert_between(memory.awareness, 0.45, 0.5, "hit_awareness, less a look's decay")
	assert_null(perception.memory_of(THIRD), "40 degrees off the bearing")


func test_a_hit_behind_a_wall_alerts_nobody() -> void:
	var monster: Monster = _monster()
	var perception: Perception = _perception(monster)
	await wait_physics_frames(SETTLE_FRAMES)
	var back: Vector3 = -FROM_BEHIND.normalized()
	var shooter: Vector3 = monster.get_world_position() + back * 12.0
	_wall(monster.get_world_position() + back * 6.0 + Vector3.UP, Vector3(4.0, 4.0, 4.0))
	_player(OTHER, shooter)
	await wait_physics_frames(2)
	var health: float = monster.damageable.health
	monster.damageable.take_hit(DAMAGE, &"body", FROM_BEHIND, health - DAMAGE)
	await wait_physics_frames(1)
	assert_null(perception.memory_of(OTHER))
	assert_eq(perception.take_percepts().size(), 1, "the bearing still")


func test_a_spotted_player_out_of_sight_is_lost_then_forgotten() -> void:
	var archetype: MonsterArchetype = MonsterFixtures.ashmaw()
	archetype.perception.lost_sight_seconds = LOST_SIGHT_SECONDS
	archetype.perception.memory_seconds = MEMORY_SECONDS
	var perception: Perception = _perception(_monster(archetype))
	await wait_physics_frames(SETTLE_FRAMES)
	var near: Vector3 = _feet_for(perception, 4.0, 0.0)
	var player: Player = _player(OTHER, near, STAND, Vector3(4.0, 0.0, 0.0))
	await _frames_until(func() -> bool: return perception.spotted_peers().has(OTHER), 60)
	var memory: PlayerMemory = perception.memory_of(OTHER)
	assert_true(memory.spotted)
	_pose(player, _feet_for(perception, 40.0, 0.0))
	await _frames_until(func() -> bool: return not memory.spotted, 90)
	var lost_after: float = perception.now() - memory.seen_at
	assert_between(lost_after, LOST_SIGHT_SECONDS, LOST_SIGHT_SECONDS + NOTICE_SLACK, "lost")
	assert_almost_eq(memory.awareness, 1.0, 0.03, "held until lost, then falling")
	assert_eq(perception.memory_of(OTHER), memory, "still remembered")
	assert_false(perception.spotted_peers().has(OTHER))
	await _frames_until(func() -> bool: return perception.memory_of(OTHER) == null, 90)
	var forgotten_after: float = perception.now() - memory.seen_at
	assert_between(forgotten_after, MEMORY_SECONDS, MEMORY_SECONDS + NOTICE_SLACK, "forgotten")
	assert_lt(memory.awareness, 1.0, "it had started to fall")


func test_a_player_who_leaves_is_forgotten() -> void:
	var perception: Perception = _perception(_monster())
	await wait_physics_frames(SETTLE_FRAMES)
	_player(OTHER, _feet_for(perception, 6.0, 0.0))
	await wait_physics_frames(_ticks(0.3))
	assert_not_null(perception.memory_of(OTHER))
	watch_signals(perception)
	Combat.enemies.forget_peer(OTHER)
	assert_null(perception.memory_of(OTHER))
	assert_signal_emitted_with_parameters(perception, "forgot_peer", [OTHER])


func test_it_senses_nothing_for_a_monster_that_is_not_the_hosts_own() -> void:
	var monster: Monster = _monster()
	var perception: Perception = _perception(monster)
	await wait_physics_frames(SETTLE_FRAMES)
	_player(OTHER, _feet_for(perception, 6.0, 0.0))
	monster.is_replica = true
	var looks: int = perception.sight.looks
	var health: float = monster.damageable.health
	monster.damageable.take_hit(DAMAGE, &"body", FROM_BEHIND, health - DAMAGE)
	perception.hear(Percept.new(Percept.Kind.THREAT, STAND_AT, perception.now(), 0.8))
	for frame: int in _ticks(0.3):
		await wait_physics_frames(1)
		perception.tick(1.0 / Engine.physics_ticks_per_second)
	assert_false(perception.is_live())
	assert_eq(perception.sight.looks, looks, "no look")
	assert_null(perception.memory_of(OTHER))
	assert_true(perception.take_percepts().is_empty(), "no hit, nothing heard")
	monster.is_replica = false


func test_it_senses_nothing_where_this_peer_is_not_the_host() -> void:
	var branch: Node3D = Node3D.new()
	_world.add_child(branch)
	get_tree().set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	var link: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	assert_eq(link.create_client("127.0.0.1", NOBODY_PORT), OK)
	branch.multiplayer.multiplayer_peer = link
	var monster: Monster = _monster()
	monster.reparent(branch)
	var perception: Perception = _perception(monster)
	_player(OTHER, _feet_for(perception, 6.0, 0.0))
	perception.hear(Percept.new(Percept.Kind.THREAT, STAND_AT, perception.now(), 0.8))
	for frame: int in _ticks(0.3):
		await get_tree().physics_frame
		perception.tick(1.0 / Engine.physics_ticks_per_second)
	assert_false(perception.is_live(), "a client still connecting")
	assert_eq(perception.sight.looks, 0, "no look")
	assert_true(perception.take_percepts().is_empty(), "nothing heard")
	link.close()
	get_tree().set_multiplayer(null, branch.get_path())


func test_a_dead_monster_senses_nothing() -> void:
	var monster: Monster = _monster()
	var perception: Perception = _perception(monster)
	await wait_physics_frames(SETTLE_FRAMES)
	monster.damageable.set_health(0.0)
	assert_eq(monster.state, MonsterStateId.Id.DEAD)
	_player(OTHER, _feet_for(perception, 6.0, 0.0))
	var looks: int = perception.sight.looks
	await wait_physics_frames(_ticks(0.3))
	assert_false(perception.is_live())
	assert_eq(perception.sight.looks, looks)
	assert_null(perception.memory_of(OTHER))


func test_a_monster_without_a_head_turn_on_its_mind_asks_for_none() -> void:
	var perception: Perception = _perception(_monster())
	await wait_physics_frames(SETTLE_FRAMES)
	assert_eq(perception.take_look_request(), Vector3.INF)
	assert_null(perception.focus(), "it knows of nothing")


func test_it_sees_whether_a_player_is_shielded() -> void:
	var perception: Perception = _perception(_monster())
	await wait_physics_frames(SETTLE_FRAMES)
	_player(OTHER, _feet_for(perception, 6.0, 0.0))
	var health: float = FULL_HEALTH
	var roster: VitalsRoster = Combat.player_health._roster
	roster.take_condition(OTHER, ALIVE, health, NetManager.session_time() + TIMER_FAR_OFF, true)
	await wait_physics_frames(_ticks(0.3))
	var memory: PlayerMemory = perception.memory_of(OTHER)
	assert_not_null(memory, "seen")
	if memory == null:
		return
	assert_true(memory.seen_protected, "shielded (a respawn or revive)")
	roster.take_condition(OTHER, ALIVE, health, NetManager.session_time(), true)
	await wait_physics_frames(_ticks(0.3))
	assert_false(memory.seen_protected, "and then not")
