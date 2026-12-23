extends CombatCase
## Giving up on the host (offline, baked ground): the hit that leaves a
## monster at half its health throws it in a stagger, and it then goes home
## whatever it hears or sees, lies down there, can still be hurt and killed,
## and counts for nothing in its pack; an ordinary Ashmaw never does.

const YIELD: int = MonsterStateId.Id.YIELD
const HOST: int = 1
const SHARE: float = 0.5
const SHARE_ALONE: float = 0.65
## How far from where the fight is the den is, m.
const DEN_OFF: Vector3 = Vector3(9.0, 0.0, 6.0)
## The heavy stagger, and the walk home at yield_speed, with time to spare, s.
const STAGGER_LIMIT: float = 1.5
const HOME_LIMIT: float = 20.0


func before_each() -> void:
	super.before_each()
	archetype.yield_health_share = SHARE
	archetype.yield_health_share_alone = SHARE_ALONE
	archetype.stagger_immunity_seconds = 0.0
	# Its den is there for it to go home to, but no pack is.
	packs.automatic = false
	var den: Node3D = Node3D.new()
	den.name = "DenA"
	den.add_to_group(DEN_GROUP)
	den.position = WorldOrigin.to_local(STAND_AT + DEN_OFF)
	_world.add_child(den)


## Hurts `monster` for `share` of its health, from the front.
func _hurt(monster: Monster, share: float) -> void:
	var amount: float = archetype.max_health * share
	Combat.damage_target(monster.get_target_id(), amount, &"body", HOST, Vector3.BACK)


## A monster in the middle of a hunt that has just given up over a hit.
func _beaten() -> Monster:
	var monster: Monster = await _engaged()
	if monster == null:
		return null
	_hurt(monster, SHARE)
	await wait_physics_frames(2)
	return monster


func test_half_its_health_gone_it_staggers_and_goes_home() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster)
	watch_signals(monster)
	_hurt(monster, SHARE - 0.02)
	await wait_physics_frames(2)
	assert_false(monster.has_given_up(), "not yet")
	_hurt(monster, 0.03)
	await wait_physics_frames(2)
	assert_eq(monster.state, STAGGER)
	assert_eq(monster.state_aux, MonsterStateId.STAGGER_HEAVY, "whatever its poise")
	assert_true(monster.has_given_up(), "from the moment of the hit")
	assert_signal_emit_count(monster, "gave_up", 1)
	assert_true(await _until_in(monster, YIELD, STAGGER_LIMIT), "then it leaves")
	assert_eq(monster.state_aux, MonsterStateId.YIELD_WALKING)
	assert_eq(_brain(monster).quarry, 0, "it hunts nobody")
	assert_signal_emit_count(monster, "gave_up", 1, "it says so once")


func test_it_walks_home_slowly_lies_down_and_stays() -> void:
	var monster: Monster = await _beaten()
	assert_true(await _until_in(monster, YIELD, STAGGER_LIMIT))
	var fastest: Array[float] = [0.0]
	var lying: Callable = func() -> bool:
		fastest[0] = maxf(fastest[0], _speed(monster))
		return monster.state_aux == MonsterStateId.YIELD_LYING
	assert_true(await _frames_until(lying, _ticks(HOME_LIMIT)) <= _ticks(HOME_LIMIT), "home")
	assert_almost_eq(fastest[0], archetype.yield_speed, 0.15, "at its own slow pace")
	var off: float = _flat(monster.get_world_position() - (STAND_AT + DEN_OFF))
	assert_lt(off, archetype.yield_rest_radius + archetype.arrive_distance, "by its den")
	var bed: Vector3 = monster.get_world_position()
	await wait_seconds(1.0)
	assert_eq([monster.state, monster.state_aux], [YIELD, MonsterStateId.YIELD_LYING])
	assert_lt(_flat(monster.get_world_position() - bed), 0.1, "it stays there")


func test_nothing_it_hears_or_sees_turns_it_back() -> void:
	var monster: Monster = await _beaten()
	assert_true(await _until_in(monster, YIELD, STAGGER_LIMIT))
	var before: int = _states_of(monster).size()
	for burst: int in 4:
		_presence(monster.get_world_position() + Vector3.LEFT * 4.0, &"rifle_fire")
		_pose(victim, monster.get_world_position() + Vector3(0.0, 0.0, -3.0))
		await wait_seconds(0.4)
	assert_eq(monster.state, YIELD)
	assert_eq(_states_of(monster).size(), before, "it entered nothing else")
	assert_eq(blows, [] as Array[Array], "and nobody was bitten")


func test_staggered_on_its_way_home_it_goes_on_home() -> void:
	var monster: Monster = await _beaten()
	assert_true(await _until_in(monster, YIELD, STAGGER_LIMIT))
	await wait_physics_frames(SETTLE)
	Combat.damage_target(monster.get_target_id(), 60.0, &"throat", HOST, Vector3.BACK)
	await wait_physics_frames(2)
	assert_eq(monster.state, STAGGER, "it can still be knocked about")
	assert_true(monster.has_given_up())
	assert_true(await _until_in(monster, YIELD, STAGGER_LIMIT))
	var after: Array[int] = _states_of(monster).slice(-3)
	assert_eq(after, [YIELD, STAGGER, YIELD] as Array[int], "never back to the hunt")


func test_it_can_be_killed_on_its_way() -> void:
	var monster: Monster = await _beaten()
	assert_true(await _until_in(monster, YIELD, STAGGER_LIMIT))
	_hurt(monster, 1.0)
	await wait_physics_frames(2)
	assert_eq(monster.state, MonsterStateId.Id.DEAD)


func test_facing_one_player_it_gives_up_sooner() -> void:
	packs.one_player = true
	var monster: Monster = await _engaged()
	_hurt(monster, 1.0 - SHARE_ALONE)
	await wait_physics_frames(2)
	assert_true(monster.has_given_up())


func test_an_ashmaw_never_gives_up() -> void:
	archetype.yield_health_share = 0.0
	archetype.yield_health_share_alone = 0.0
	packs.one_player = true
	var monster: Monster = await _engaged()
	_hurt(monster, 0.95)
	await wait_physics_frames(2)
	assert_true(monster.damageable.is_alive())
	assert_false(monster.has_given_up())


func test_it_leaves_its_packs_hunt_and_no_one_follows_it() -> void:
	var monster: Monster = await _engaged()
	var brain: MonsterBrain = _brain(monster)
	var mate: Monster = _brainy(STAND_AT + Vector3(-6.0, 0.0, 4.0))
	brain.coordinator.join_engagement(brain.id, PEER)
	await wait_physics_frames(2)
	assert_eq(packs.minds.leader_of(DEN), monster, "it led")
	_hurt(monster, SHARE)
	assert_true(await _until_in(monster, YIELD, STAGGER_LIMIT))
	await wait_physics_frames(2)
	assert_eq(brain.coordinator._members[brain.id].peer, 0, "out of the hunt")
	assert_eq(packs.minds.leader_of(DEN), mate, "and leads no more")


func test_roused_it_is_itself_again() -> void:
	var monster: Monster = await _beaten()
	assert_true(await _until_in(monster, YIELD, STAGGER_LIMIT))
	var point: Vector3 = STAND_AT + Vector3(-5.0, 0.0, 5.0)
	monster.set_state(MonsterStateId.Id.INVESTIGATE, point, Percept.Kind.THREAT)
	assert_false(monster.has_given_up())
	await wait_physics_frames(3)
	assert_ne(monster.state, YIELD)
