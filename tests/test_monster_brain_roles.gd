extends BrainCase
## Who may think, and how a hunting pack spaces itself, on baked ground. A
## replica's brain never moves it or decides anything, nor does the brain of
## a monster on a peer that is not the host, even called straight, with a
## player in plain view; two packmates hunting one player keep apart and
## take different slots round them; packmates set down too close push
## apart; one that goes leaves its pack; and a hunted player who leaves is
## forgotten by the brain, its pack and the bite judge, and searched for
## where last seen.

const PEER: int = 2
const SETTLE: int = 4
const WALK: Vector3 = Vector3(4.0, 0.0, 0.0)
## A player in plain view of a monster at STAND_AT facing −Z, m.
const IN_VIEW: Vector3 = Vector3(0.0, 0.0, -8.0)
## How many ticks a test calls a brain for.
const THINK_TICKS: int = 90
## A port nothing listens on, so a client there stays connecting.
const NOBODY_PORT: int = 47807
## The spacing test: where the pack stands, and its quarry facing it, m.
const PACKMATE_APART: Vector3 = Vector3(3.0, 0.0, 0.0)
const QUARRY_AHEAD: Vector3 = Vector3(1.5, 0.0, -12.0)
const SPOT_SECONDS: float = 3.0
const HUNT_WATCH: float = 4.0
const KEEP_APART: float = 1.8
## A hunter is still after its quarry in these: hunting it or attacking it.
const ATTACKING: Array[int] = [
	MonsterStateId.Id.HUNT, MonsterStateId.Id.WINDUP, MonsterStateId.Id.STRIKE,
	MonsterStateId.Id.RECOVER,
]
## Packmates set down this close, m, and how long they have to part, s.
const TOO_CLOSE: Vector3 = Vector3(1.0, 0.0, 0.0)
const PUSH_SECONDS: float = 2.5
const SLACK: float = 0.5
const SETTLE_SECONDS: float = 0.5

var _branch: Node = null


func after_each() -> void:
	if is_instance_valid(_branch):
		_branch.multiplayer.multiplayer_peer.close()
		get_tree().set_multiplayer(null, _branch.get_path())
	_branch = null
	super.after_each()


func test_a_replicas_brain_never_moves_it_or_decides() -> void:
	var replica: Monster = _brainy(STAND_AT, 0.0, DEN, true)
	assert_true(await _until_baked(), "the ground is baked")
	_player(PEER, STAND_AT + IN_VIEW, STAND, WALK)
	await _thinks_alone(replica)
	assert_false(_brain(replica).is_live())


func test_a_brain_where_this_peer_is_not_the_host_never_moves_it_or_decides() -> void:
	assert_true(await _until_baked(), "the ground is baked")
	_branch = Node.new()
	add_child_autofree(_branch)
	get_tree().set_multiplayer(SceneMultiplayer.new(), _branch.get_path())
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	assert_eq(peer.create_client("127.0.0.1", NOBODY_PORT), OK)
	_branch.multiplayer.multiplayer_peer = peer
	var monster: Monster = MONSTER_SCENE.instantiate()
	monster.archetype = archetype
	monster.prepare(FIRST_BRAIN_ID + 1000 + _made, &"ashmaw", DEN, false, Combat.enemies)
	monster.transform = Transform3D(Basis.IDENTITY, WorldOrigin.to_local(STAND_AT))
	# Its brain is given the host's baked ground, so only the host check stops it.
	_brain(monster).packs = packs
	entered[monster.get_target_id()] = []
	monster.state_entered.connect(_note.bind(monster.get_target_id()))
	_branch.add_child(monster)
	_player(PEER, STAND_AT + IN_VIEW, STAND, WALK)
	await _thinks_alone(monster)
	assert_false(_brain(monster).is_live())


func test_two_hunting_packmates_keep_apart_and_take_different_slots() -> void:
	var first: Monster = _brainy()
	var second: Monster = _brainy(STAND_AT + PACKMATE_APART)
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(SETTLE)
	# Facing the pack, standing still.
	_player(PEER, STAND_AT + QUARRY_AHEAD, STAND, Vector3.ZERO, PI)
	var hunting: Callable = func() -> bool:
		return first.state == MonsterStateId.Id.HUNT and second.state == MonsterStateId.Id.HUNT
	await _frames_until(hunting, _ticks(SPOT_SECONDS))
	assert_true(hunting.call(), "both hunt")
	var closest: float = INF
	var slots: Dictionary[int, Array] = {first.get_target_id(): [], second.get_target_id(): []}
	for frame: int in _ticks(HUNT_WATCH):
		await get_tree().physics_frame
		if not hunting.call():
			continue
		closest = minf(closest, _flat(first.get_world_position() - second.get_world_position()))
		for monster: Monster in [first, second]:
			var hunt: HuntState = _brain(monster).current_state() as HuntState
			slots[monster.get_target_id()].append(hunt.slot)
	gut.p("Closest while hunting: %.2f m; slots %s / %s" % [
		closest, slots[first.get_target_id()].back(), slots[second.get_target_id()].back()
	])
	var after: Callable = func(monster: Monster) -> bool: return ATTACKING.has(monster.state)
	assert_true(after.call(first) and after.call(second), "still after the player")
	assert_gte(closest, KEEP_APART, "never stacked")
	var first_slots: Array = slots[first.get_target_id()]
	var second_slots: Array = slots[second.get_target_id()]
	for index: int in first_slots.size():
		if first_slots[index] >= 0 or second_slots[index] >= 0:
			assert_ne(first_slots[index], second_slots[index], "never the same slot")
	assert_gte(first_slots.back(), 0, "a slot each")
	assert_gte(second_slots.back(), 0)


func test_packmates_set_down_too_close_push_apart_as_they_stand() -> void:
	var first: Monster = _brainy()
	var second: Monster = _brainy(STAND_AT + TOO_CLOSE)
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(_ticks(PUSH_SECONDS))
	var apart: float = _flat(first.get_world_position() - second.get_world_position())
	gut.p("Apart after %.1f s: %.2f m" % [PUSH_SECONDS, apart])
	assert_gte(apart, KEEP_APART, "pushed apart")
	assert_lte(apart, first.archetype.separation_distance + SLACK, "and no further than need be")
	assert_eq([first.state, second.state], [MonsterStateId.Id.ROAM, MonsterStateId.Id.ROAM])


func test_a_packmate_that_goes_leaves_its_pack() -> void:
	var first: Monster = _brainy()
	var second: Monster = _brainy(STAND_AT + TOO_CLOSE)
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(SETTLE)
	var minds: PackMinds = packs.minds
	var coordinator: PackCoordinator = minds.coordinator_for(DEN)
	assert_eq(minds.leader_of(DEN), first, "the lower id leads")
	assert_ne(coordinator.separation(second.get_target_id()), Vector3.ZERO, "pushed off it")
	first.queue_free()
	await wait_physics_frames(SETTLE)
	assert_eq(minds.leader_of(DEN), second, "the one left leads")
	assert_eq(coordinator.separation(second.get_target_id()), Vector3.ZERO, "nobody to push off")
	assert_eq(minds.members(), [second] as Array[Monster])


func test_a_hunted_player_who_leaves_is_forgotten_by_all_and_searched_for() -> void:
	var monster: Monster = _brainy()
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(SETTLE)
	var feet: Vector3 = STAND_AT + QUARRY_AHEAD
	var player: Player = _player(PEER, feet, STAND, WALK)
	assert_true(await _until_in(monster, MonsterStateId.Id.HUNT, SPOT_SECONDS), "it hunts")
	var brain: MonsterBrain = _brain(monster)
	var id: int = monster.get_target_id()
	var hunt: HuntState = brain.current_state() as HuntState
	await _frames_until(func() -> bool: return hunt.slot >= 0, SETTLE * 4)
	assert_gte(hunt.slot, 0, "in its pack's hunt")
	var judge: StrikeJudge = Combat.get_node_or_null(^"Enemies/StrikeJudge") as StrikeJudge
	assert_not_null(judge, "the judge is the EnemySync's child")
	if judge == null:
		return
	assert_eq(judge, Combat.enemies.strike_judge)
	assert_true(Combat.enemies.peer_forgotten.is_connected(judge.forget_peer), "it forgets too")
	player.queue_free()
	Combat.forget_peer(PEER)
	assert_null(brain.perception.memory_of(PEER), "its perception forgot them")
	var view: Dictionary = {PackCoordinator.POSITION: feet, PackCoordinator.TIME: brain.now()}
	assert_eq(brain.coordinator.slot_index_for(id, PEER, view, brain.now()), -1, "and its pack")
	assert_true(await _until_in(monster, MonsterStateId.Id.SEARCH, SETTLE_SECONDS), "it searches")
	var searching: Array = _last(monster, MonsterStateId.Id.SEARCH)
	assert_lte(_flat(searching[1] - feet), SLACK, "where it last saw them")


## Calls `monster`'s brain straight for THINK_TICKS ticks and checks it
## stayed put and in the state it was in, decided nothing and perceived
## nothing.
func _thinks_alone(monster: Monster) -> void:
	await wait_physics_frames(SETTLE)
	var brain: MonsterBrain = _brain(monster)
	var at: Vector3 = monster.get_world_position()
	var state: int = monster.state
	var param: Vector3 = monster.state_param
	var states_before: int = entered[monster.get_target_id()].size()
	for tick: int in THINK_TICKS:
		brain.think(1.0 / Engine.physics_ticks_per_second)
		await get_tree().physics_frame
	assert_eq(monster.get_world_position(), at, "never moved")
	assert_eq([monster.state, monster.state_param], [state, param], "never decided")
	assert_eq(entered[monster.get_target_id()].size(), states_before, "no state entered")
	assert_null(brain.steering, "it never began to think")
	assert_null(brain.perception.memory_of(PEER), "and perceived nothing")
