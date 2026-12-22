extends CombatCase
## A monster's attack on the host, offline, on baked ground: it winds up,
## strikes and recovers to the attack's timings, its pack counting the
## windup as it begins, and bites a player standing in reach once, in the
## first tick at the contact, through StrikeJudge and PlayerHealth, its token
## going back as it recovers; the windup brakes it to rest well before the
## commit and turns it no faster than windup_turn_rate until the commit,
## after which nothing moves, and it skids round no faster than
## recover_turn_rate after; it leads a victim seen moving; a strike with
## nobody to meet carries it its whole travel; and it calls the windup off
## for a victim who goes down, and gives it up for one who backs off out of
## reach. Staggers are in test_monster_brain_stagger.gd, the pace of the
## hunt in test_monster_brain_hunt.gd.

## The turn test's windup turn rate, degrees per second (the motor would
## turn at 180), and how far its body is turned away from its victim, to
## the left, degrees.
const SLOW_TURN: float = 90.0
const TURNED_AWAY: float = 90.0
## Where a victim who backs off goes, m ahead: past the lunge's abort range.
const BACKED_OFF: float = 5.0
## How a victim drawn walking across its front moves, m/s.
const CROSSING: Vector3 = Vector3(4.0, 0.0, 0.0)
## How long a test waits for an attack to begin, s.
const ATTACK_SECONDS: float = 2.0
const SLACK: float = 0.05


func _tick() -> float:
	return 1.0 / Engine.physics_ticks_per_second


func test_it_winds_up_strikes_and_recovers_on_time_and_bites_once() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	var lunge: MonsterAttack = monster.archetype.get_attack(LUNGE)
	assert_true(await _until_in(monster, WINDUP, ATTACK_SECONDS), "it attacks")
	assert_eq(monster.state_aux, LUNGE, "the lunge, in its reach")
	var wound_up_at: Vector3 = monster.get_world_position()
	var judge: StrikeJudge = Combat.enemies.strike_judge
	var queued_at: float = NAN
	var budget: float = lunge.windup_seconds + lunge.travel_seconds + lunge.recover_seconds + 0.5
	for frame: int in _ticks(budget):
		await get_tree().physics_frame
		if is_nan(queued_at) and judge.pending_count() > 0:
			queued_at = _brain(monster).now()
		if monster.state == HUNT:
			break
	assert_eq(monster.state, HUNT, "and hunts again")
	var windup: float = _started(monster, WINDUP)
	var strike: float = _started(monster, STRIKE)
	var recover: float = _started(monster, RECOVER)
	var hunt: float = _started(monster, HUNT)
	gut.p("Windup %.3f s, strike %.3f s, recover %.3f s" % [
		strike - windup, recover - strike, hunt - recover
	])
	# A gap between two stamps can come out a hair short of what was authored.
	var late: float = _tick() + EXACT
	assert_between(strike - windup, lunge.windup_seconds - EXACT, lunge.windup_seconds + late)
	assert_between(recover - strike, lunge.travel_seconds - EXACT, lunge.travel_seconds + late)
	assert_between(hunt - recover, lunge.recover_seconds - EXACT, lunge.recover_seconds + late)
	assert_eq(windups.size(), 1, "its pack counted the windup")
	if windups.size() == 1:
		assert_almost_eq(windups[0][2] as float, windup, EXACT, "as it began")
	var contact: float = strike + lunge.contact_at
	assert_between(queued_at, contact - EXACT, contact + _tick() - EXACT, "bit at the contact")
	var struck: Array = _last(monster, STRIKE)
	assert_eq(struck[2], LUNGE)
	assert_almost_eq(struck[1] as Vector3, Vector3.FORWARD, Vector3.ONE * EXACT, "straight at it")
	assert_eq(_last(monster, RECOVER)[2], LUNGE, "recovering from the lunge")
	assert_eq(blows.size(), 1, "bitten once")
	if blows.size() == 1:
		assert_eq(blows[0][0], PEER)
		assert_eq(blows[0][1], lunge.damage)
		assert_eq(blows[0][3], &"ashmaw_lunge")
	var health: PlayerHealth = Combat.player_health
	assert_eq(health.get_health(PEER), health.settings.max_health - lunge.damage, "and hurt")
	var lunged: float = _flat(monster.get_world_position() - wound_up_at)
	gut.p("Lunged %.2f m of %.2f" % [lunged, lunge.travel_distance])
	assert_lt(lunged, lunge.travel_distance * 0.5, "it stopped at its victim, not through them")
	assert_eq(released.size(), 1, "its token went back")
	if released.size() == 1:
		assert_almost_eq(released[0][2] as float, recover, EXACT, "as it began to recover")
		assert_true(released[0][3], "used: its cooldown runs")


func test_the_windup_brakes_it_to_rest_from_stalk_speed_before_the_commit() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	var lunge: MonsterAttack = monster.archetype.get_attack(LUNGE)
	monster.velocity = Vector3.FORWARD * monster.archetype.stalk_speed
	assert_true(_brain(monster).begin_attack(LUNGE, PEER), "an attack begins")
	var frames: int = await _frames_until(func() -> bool: return _speed(monster) <= AT_REST, 60)
	var stopped_in: float = _seconds(frames)
	gut.p("At rest %.3f s into the windup, from %.1f m/s" % [
		stopped_in, monster.archetype.stalk_speed
	])
	assert_eq(monster.state, WINDUP)
	assert_lte(stopped_in, 0.3, "within 0.3 s")
	assert_lt(stopped_in, lunge.commit_at, "before the commit")
	var at: Vector3 = monster.get_world_position()
	await _frames_until(func() -> bool: return monster.state != WINDUP, _ticks(1.0))
	assert_lt(_flat(monster.get_world_position() - at), AT_REST, "and stays there")


func test_it_turns_no_faster_than_its_windup_rate_then_locks_at_the_commit() -> void:
	archetype.windup_turn_rate = SLOW_TURN
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	var lunge: MonsterAttack = monster.archetype.get_attack(LUNGE)
	var brain: MonsterBrain = _brain(monster)
	# Its body set down turned away, the victim on its right.
	monster.motor.facing = wrapf(monster.motor.facing + deg_to_rad(TURNED_AWAY), -PI, PI)
	monster.global_rotation.y = monster.motor.facing
	assert_true(brain.begin_attack(LUNGE, PEER))
	var windup: WindupState = brain.current_state() as WindupState
	var start: float = monster.motor.facing
	var fastest: float = 0.0
	var last: float = start
	while not windup.is_locked() and monster.state == WINDUP:
		await get_tree().physics_frame
		fastest = maxf(fastest, absf(angle_difference(last, monster.motor.facing)) / _tick())
		last = monster.motor.facing
	var turned: float = rad_to_deg(absf(angle_difference(start, monster.motor.facing)))
	gut.p("Turned %.1f° by the commit, at most %.1f°/s" % [turned, rad_to_deg(fastest)])
	assert_lte(rad_to_deg(fastest), SLOW_TURN + SLACK, "no faster than the windup's rate")
	assert_gte(turned, SLOW_TURN * (lunge.commit_at - 2.0 * _tick()) - SLACK, "and at it")
	assert_lt(monster.head_yaw, -0.1, "its head turned towards the victim, on its right")
	var locked: Vector3 = windup.direction()
	var facing: float = monster.motor.facing
	var head: float = monster.head_yaw
	var slipped: float = rad_to_deg(MonsterMotor.forward_of(facing).angle_to(locked))
	assert_almost_eq(slipped, monster.archetype.max_side_slip, SLACK, "locked no further off")
	# The victim steps round to its left; nothing follows them now.
	_pose(victim, STAND_AT + Vector3.LEFT * AHEAD)
	await _frames_until(func() -> bool: return monster.state != WINDUP, _ticks(1.0))
	assert_eq(monster.state, STRIKE)
	assert_almost_eq(monster.motor.facing, facing, EXACT, "the body held still")
	assert_almost_eq(monster.state_param, locked, Vector3.ONE * EXACT, "it strikes the locked way")
	var head_moved: float = 0.0
	while monster.state == STRIKE:
		head_moved = maxf(head_moved, absf(monster.head_yaw - head))
		await get_tree().physics_frame
	assert_almost_eq(head_moved, 0.0, EXACT, "and the head, through the strike")
	start = monster.motor.facing
	last = start
	fastest = 0.0
	while monster.state == RECOVER:
		await get_tree().physics_frame
		fastest = maxf(fastest, absf(angle_difference(last, monster.motor.facing)) / _tick())
		last = monster.motor.facing
	turned = rad_to_deg(absf(angle_difference(start, last)))
	var skid: float = monster.archetype.recover_turn_rate
	gut.p("Skidded round %.1f° as it recovered, at most %.1f°/s" % [turned, rad_to_deg(fastest)])
	assert_lte(rad_to_deg(fastest), skid + SLACK, "it skids round no faster than its rate")
	assert_gte(turned, skid * lunge.recover_seconds * 0.5, "towards where the victim went")


func test_it_leads_a_victim_seen_moving_by_lead_seconds_at_the_commit() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	var lunge: MonsterAttack = monster.archetype.get_attack(LUNGE)
	_pose(victim, victim.get_world_position(), STAND, CROSSING, PI)
	var brain: MonsterBrain = _brain(monster)
	assert_true(brain.begin_attack(LUNGE, PEER))
	var windup: WindupState = brain.current_state() as WindupState
	await _frames_until(windup.is_locked, _ticks(1.0))
	var memory: PlayerMemory = brain.perception.memory_of(PEER)
	var drawn: Vector3 = memory.position_at(brain.perception.now())
	var led: Vector3 = drawn + CROSSING * lunge.lead_seconds - brain.position
	var straight: Vector3 = drawn - brain.position
	var off: float = rad_to_deg(Vector3(led.x, 0.0, led.z).angle_to(windup.direction()))
	var lead: float = rad_to_deg(Vector3(straight.x, 0.0, straight.z).angle_to(windup.direction()))
	gut.p("Locked %.1f° off the led aim, %.1f° ahead of the victim" % [off, lead])
	assert_lt(off, 1.0, "at where they will be lead_seconds on")
	assert_gt(lead, 20.0, "well ahead of where they are")


func test_a_strike_with_nobody_to_meet_carries_it_its_whole_travel() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	var lunge: MonsterAttack = monster.archetype.get_attack(LUNGE)
	assert_true(await _until_in(monster, WINDUP, ATTACK_SECONDS), "it attacks")
	var windup: WindupState = _brain(monster).current_state() as WindupState
	await _frames_until(windup.is_locked, _ticks(1.0))
	# Down after the commit: the strike goes on, but meets nobody open to it.
	_set_condition(PEER, PlayerCondition.Kind.DOWNED)
	assert_true(await _until_in(monster, STRIKE, lunge.windup_seconds), "it strikes")
	var from: Vector3 = monster.get_world_position()
	var along: Vector3 = monster.state_param
	assert_true(await _until_in(monster, RECOVER, lunge.travel_seconds + SLACK), "and recovers")
	var went: Vector3 = monster.get_world_position() - from
	gut.p("Travelled %.3f m of %.2f" % [_flat(went), lunge.travel_distance])
	assert_almost_eq(went.dot(along), lunge.travel_distance, SLACK, "the whole travel")
	assert_almost_eq(_flat(went - along * went.dot(along)), 0.0, SLACK, "along its locked way")
	assert_eq(blows.size(), 0, "and bites nobody")


func test_a_victim_who_goes_down_calls_the_windup_off() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	var lunge: MonsterAttack = monster.archetype.get_attack(LUNGE)
	assert_true(await _until_in(monster, WINDUP, ATTACK_SECONDS), "it attacks")
	_set_condition(PEER, PlayerCondition.Kind.DOWNED)
	assert_true(await _until_in(monster, RECOVER, lunge.commit_at), "it calls it off")
	var windup: float = _started(monster, WINDUP)
	var recover: Array = _last(monster, RECOVER)
	assert_lt(recover[3] - windup, lunge.commit_at, "before the commit")
	assert_eq(recover[2], MonsterStateId.RECOVER_CALLED_OFF, "aux: called off")
	assert_true(_last(monster, STRIKE).is_empty(), "no strike")
	await _frames_until(func() -> bool: return monster.state != RECOVER, _ticks(1.0))
	var seconds: float = monster.archetype.called_off_recover_seconds
	var took: float = monster.state_started_at - recover[3]
	assert_between(took, seconds - EXACT, seconds + _tick() + EXACT, "it gathers itself briefly")
	assert_eq(blows.size(), 0, "nobody bitten")


func test_a_victim_who_backs_off_out_of_reach_is_hunted_again() -> void:
	var monster: Monster = await _engaged()
	assert_not_null(monster, "it hunts")
	if monster == null:
		return
	var lunge: MonsterAttack = monster.archetype.get_attack(LUNGE)
	assert_true(await _until_in(monster, WINDUP, ATTACK_SECONDS), "it attacks")
	_pose(victim, STAND_AT + Vector3.FORWARD * BACKED_OFF, STAND, Vector3.ZERO, PI)
	assert_true(await _until_in(monster, HUNT, lunge.commit_at), "it gives the windup up")
	var windup: float = _started(monster, WINDUP)
	var hunt: float = _started(monster, HUNT)
	assert_lt(hunt - windup, lunge.commit_at, "before the commit")
	assert_eq(monster.state_aux, PEER, "and hunts its victim")
	assert_true(_last(monster, STRIKE).is_empty(), "no strike")
	assert_eq(released.size(), 1, "its token went back")
	if released.size() == 1:
		assert_almost_eq(released[0][2] as float, hunt, EXACT, "as it gave up")
		assert_true(released[0][3], "used: the windup had begun")
