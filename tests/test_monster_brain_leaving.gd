extends CombatCase
## How the host's monster brain leaves a howl, a hunt or an attack, offline,
## on baked ground: a howl at a player forgotten meanwhile hunts nobody; a
## hunter that has not seen its quarry for lost_sight_seconds looks into
## where it last saw them; one whose quarry it cannot get at gives them up;
## one that sees its quarry go down hunts another
## it has spotted, else searches, and never goes back to the body, nor
## after a windup it called off for them; and what it looks into sets its
## pace (a threat hurried, a presence not).

const INVESTIGATE: int = MonsterStateId.Id.INVESTIGATE
const SEARCH: int = MonsterStateId.Id.SEARCH
const HOWL: int = MonsterStateId.Id.HOWL
const OTHER_PEER: int = 3
## The quarry stands this far ahead, m: out of the attacks' reach and of
## token_max_distance, so the hunter only closes in. The second player
## stands a little farther off, beside it.
const FAR_AHEAD: float = 10.0
## Past the end of the ground, further than any attack reaches, m.
const OUT_OF_REACH: float = 6.0
const SECOND_AT: Vector3 = Vector3(3.0, 0.0, -11.0)
## Slack on how soon a hunter gives up, s, and how long it may take to
## see a change and decide, s.
const DECIDE_SECONDS: float = 0.5
## Sounds made this far ahead of it, m, and how its pace is judged: at
## least PACE_SHARE of the pace it should go at, at most AT_PACE more.
const SOUND_AHEAD: Vector3 = Vector3(0.0, 0.0, -14.0)
const PACE_SHARE: float = 0.9
const AT_PACE: float = 0.1
const WALK_SECONDS: float = 4.0
const SPOT_WAIT: float = 3.0


func test_a_howl_at_a_player_forgotten_meanwhile_hunts_nobody() -> void:
	var monster: Monster = _brainy()
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(SETTLE)
	var player: Player = _player(PEER, STAND_AT + Vector3.FORWARD * FAR_AHEAD)
	assert_true(await _until_in(monster, HOWL, SPOT_WAIT), "it howls at them")
	# They leave mid-howl: out of sight and forgotten by its EnemySync.
	player.remove_from_group(Player.GROUP)
	Combat.enemies.forget_peer(PEER)
	await _frames_until(func() -> bool: return monster.state != HOWL, _ticks(HOWL_SECONDS * 2.0))
	assert_ne(monster.state, HOWL, "the howl is over")
	for entry: Array in entered[monster.get_target_id()]:
		assert_false(entry[0] == HUNT and entry[2] == PEER, "no hunt names the forgotten player")
	assert_eq(monster.state, SEARCH, "it searches instead")


func test_a_hunter_that_lost_sight_of_its_quarry_looks_where_it_last_saw_them() -> void:
	var monster: Monster = await _engaged(FAR_AHEAD)
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	var seen_at: Vector3 = victim.get_world_position()
	victim.remove_from_group(Player.GROUP)
	var perception: Perception = _brain(monster).perception
	var lost: float = perception.settings.lost_sight_seconds
	assert_true(await _until_in(monster, INVESTIGATE, lost + DECIDE_SECONDS * 2.0), "it gives up")
	var memory: PlayerMemory = perception.memory_of(PEER)
	assert_not_null(memory, "still remembered")
	if memory != null:
		assert_gt(memory.unseen_for(perception.now()), lost, "after lost_sight_seconds unseen")
	var looking: Array = _last(monster, INVESTIGATE)
	assert_eq(looking[2], Percept.Kind.SIGHT, "aux: a quarry it lost sight of")
	assert_lt(_flat(looking[1] - seen_at), 0.5, "where it last saw them")


func test_a_quarry_standing_where_it_cannot_get_at_them_is_given_up() -> void:
	var monster: Monster = await _engaged(FAR_AHEAD)
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	# It follows them to near the end of the ground, then they step off it.
	var off_ground: Vector3 = STAND_AT + Vector3.FORWARD * (SLAB.z * 0.5 + OUT_OF_REACH)
	_pose(victim, off_ground + Vector3.BACK * OUT_OF_REACH * 2.0)
	await _frames_until(func() -> bool:
		return monster.get_world_position().distance_to(off_ground) < FAR_AHEAD * 2.0, _ticks(5.0))
	_pose(victim, off_ground)
	var gives_up: float = _brain(monster).settings.out_of_reach_seconds
	await wait_physics_frames(_ticks(gives_up * 0.7))
	assert_eq(monster.state, HUNT, "not at once")
	assert_true(await _until_in(monster, SEARCH, gives_up * 0.3 + DECIDE_SECONDS), "it gives up")
	var watched: int = entered[monster.get_target_id()].size()
	await wait_physics_frames(_ticks(SEARCH_SECONDS))
	assert_true(_brain(monster).perception.memory_of(PEER).visible, "it still sees them")
	for entry: Array in entered[monster.get_target_id()].slice(watched):
		assert_false(entry[0] in [HUNT, HOWL], "and lets them be")
	_pose(victim, off_ground + Vector3.BACK * OUT_OF_REACH)
	assert_true(await _until_in(monster, HUNT, SPOT_WAIT), "until they come back within reach")


func test_a_quarry_seen_going_down_is_searched_round_not_hunted() -> void:
	var monster: Monster = await _engaged(FAR_AHEAD)
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	_set_condition(PEER, PlayerCondition.Kind.DOWNED)
	assert_true(await _until_in(monster, SEARCH, DECIDE_SECONDS), "it searches")
	var watched: int = entered[monster.get_target_id()].size()
	await wait_physics_frames(_ticks(SEARCH_SECONDS * 0.5))
	for entry: Array in entered[monster.get_target_id()].slice(watched):
		assert_false(entry[0] == HUNT and entry[2] == PEER, "never back to the body")
		assert_ne(entry[0], INVESTIGATE, "nor looks into it")


func test_a_quarry_seen_going_down_gives_way_to_another_it_has_spotted() -> void:
	var monster: Monster = await _engaged(FAR_AHEAD)
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	var health: PlayerHealth = Combat.player_health
	var full: float = health.settings.max_health
	health._roster.take_condition(OTHER_PEER, PlayerCondition.Kind.ALIVE, full, 0.0, true)
	_player(OTHER_PEER, STAND_AT + SECOND_AT)
	var perception: Perception = _brain(monster).perception
	var spotted: Callable = func() -> bool:
		var other: PlayerMemory = perception.memory_of(OTHER_PEER)
		return other != null and other.spotted
	await _frames_until(spotted, _ticks(SPOT_WAIT))
	assert_true(spotted.call(), "it has spotted the other too")
	assert_eq(monster.state_aux, PEER, "still hunting the first")
	var before: int = entered[monster.get_target_id()].size()
	_set_condition(PEER, PlayerCondition.Kind.DOWNED)
	var refocused: Callable = func() -> bool:
		return monster.state == HUNT and monster.state_aux == OTHER_PEER
	await _frames_until(refocused, _ticks(DECIDE_SECONDS))
	assert_true(refocused.call(), "it hunts the other")
	var next: Array = entered[monster.get_target_id()].slice(before)
	assert_eq(next.size(), 1, "straight from one hunt to the other, no search between")


func test_after_calling_off_a_windup_on_a_victim_gone_down_it_does_not_hunt_them() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	assert_true(await _until_in(monster, WINDUP, DECIDE_SECONDS * 4.0), "it attacks")
	_set_condition(PEER, PlayerCondition.Kind.DOWNED)
	assert_true(await _until_in(monster, RECOVER, DECIDE_SECONDS * 2.0), "it calls it off")
	var called_off: int = entered[monster.get_target_id()].size()
	await _frames_until(func() -> bool: return monster.state != RECOVER, _ticks(1.0))
	assert_ne(monster.state, RECOVER, "it has gathered itself")
	for entry: Array in entered[monster.get_target_id()].slice(called_off):
		assert_false(entry[0] == HUNT and entry[2] == PEER, "not even for a tick")
	assert_eq(monster.state, SEARCH, "it searches where it stands")


func test_a_presence_is_walked_to() -> void:
	var monster: Monster = _brainy()
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(SETTLE)
	_presence(STAND_AT + SOUND_AHEAD)
	var pace: float = monster.archetype.investigate_speed
	var fastest: float = await _fastest_to(monster, Percept.Kind.PRESENCE)
	assert_between(fastest, pace * PACE_SHARE, pace + AT_PACE, "at investigate_speed")


func test_a_threat_is_hurried_to() -> void:
	var monster: Monster = _brainy()
	assert_true(await _until_baked(), "the ground is baked")
	await wait_physics_frames(SETTLE)
	assert_gt(monster.archetype.threat_speed, monster.archetype.investigate_speed + AT_PACE)
	_presence(STAND_AT + SOUND_AHEAD, &"rifle_fire_brain_test")
	var pace: float = monster.archetype.threat_speed
	var fastest: float = await _fastest_to(monster, Percept.Kind.THREAT)
	assert_between(fastest, pace * PACE_SHARE, pace + AT_PACE, "at threat_speed")


## Watches `monster` look into a sound of `kind`; returns how fast it went
## at most, m/s.
func _fastest_to(monster: Monster, kind: Percept.Kind) -> float:
	assert_true(await _until_in(monster, INVESTIGATE, DECIDE_SECONDS * 2.0), "it looks into it")
	assert_eq(monster.state_aux, kind, "aux: what drew it")
	var fastest: float = 0.0
	for frame: int in _ticks(WALK_SECONDS):
		await get_tree().physics_frame
		if monster.state != INVESTIGATE:
			break
		fastest = maxf(fastest, _speed(monster))
	gut.p("Went at up to %.2f m/s" % fastest)
	return fastest
