extends StrikeCase
## The host's bite judgement (StrikeJudge) on made-up trails: a client is
## judged where it stood when it saw the jaws close, the host's own player
## where it stands, walls block, only the nearest victim is hurt, and
## players who are down, protected, gone or forgotten are passed over; a
## late report is waited for strike_trail_wait past the victim's view. The
## geometry alone is in test_bite_geometry.gd.

const SOON: float = 0.1
const LATER: float = 0.3
## How thick the farmhouse's walls are, m.
const HOUSE_WALL: float = 0.45


func test_a_client_standing_still_is_hit_once_its_report_reaches_its_view() -> void:
	add_player(CLIENT, IN_REACH)
	# Too far from the bite to be a candidate, it never holds it up.
	var beyond: float = monster.archetype.strike_candidate_radius + 1.0
	add_player(OTHER_CLIENT, BITE + Vector3(0.0, 0.0, -beyond))
	report(CLIENT, IN_REACH, CONTACT - 0.5, CONTACT)
	bite()
	judge.process(CONTACT + SOON)
	assert_eq(bitten(), [] as Array[int], "its report does not reach its view yet")
	assert_eq(judge.pending_count(), 1)
	report(CLIENT, IN_REACH, CONTACT + REPORT_EVERY, CONTACT + LATER)
	judge.process(CONTACT + LATER)
	assert_eq(bitten(), [CLIENT] as Array[int])
	var blow: Array = health.blows[0]
	assert_eq(blow[1], lunge.damage)
	assert_almost_eq(blow[2] as Vector3, STAND_AT, Vector3.ONE * 0.05, "from the monster")
	assert_eq(blow[3], &"ashmaw_lunge")
	assert_eq(judge.pending_count(), 0)


func test_a_dodge_the_victim_saw_is_a_miss_though_it_came_back() -> void:
	add_player(CLIENT, IN_REACH)
	var view: float = CONTACT + POSE_AGE
	var dodged: Vector3 = IN_REACH + SIDESTEP
	report(CLIENT, IN_REACH, CONTACT - 0.5, CONTACT)
	report(CLIENT, dodged, CONTACT + REPORT_EVERY, view + REPORT_EVERY)
	report(CLIENT, IN_REACH, view + 2.0 * REPORT_EVERY, view + 3.0 * REPORT_EVERY)
	var radius: float = monster.archetype.victim_capsule_radius
	var height: float = PlayerStance.height_for(PlayerStance.Kind.STAND, MOVEMENT)
	var newest: Dictionary = lag.trails.sample(CLIENT, lag.trails.newest_time(CLIENT))
	var back: Vector3 = newest[PlayerTrails.FEET]
	assert_true(BiteGeometry.reaches(BITE, lunge.bite_radius, back, height, radius), "back in reach")
	assert_false(BiteGeometry.reaches(BITE, lunge.bite_radius, dodged, height, radius))
	bite()
	judge.process(CONTACT + LATER)
	assert_eq(bitten(), [] as Array[int], "judged where it stood at its view, not later")
	assert_eq(judge.pending_count(), 0)


func test_past_the_wait_the_newest_report_is_used() -> void:
	add_player(CLIENT, IN_REACH + SIDESTEP * 1.5)
	report(CLIENT, IN_REACH, CONTACT - 0.5, CONTACT + SOON)
	bite()
	var waited: float = CONTACT + POSE_AGE + lag.settings.strike_trail_wait
	judge.process(waited - SOON)
	assert_eq(bitten(), [] as Array[int], "still waiting for its report")
	judge.process(waited)
	assert_eq(bitten(), [CLIENT] as Array[int], "where it last reported, not where it is drawn")


func test_the_wait_runs_from_the_victims_view_not_the_contact() -> void:
	add_player(CLIENT, IN_REACH)
	var view: float = CONTACT + POSE_AGE
	report(CLIENT, IN_REACH, CONTACT - 0.5, CONTACT)
	bite()
	# Past the wait counted from the contact, short of it counted from the
	# view: its report of the view is still on its way.
	var wait: float = lag.settings.strike_trail_wait
	judge.process(CONTACT + wait + SOON)
	assert_eq(bitten(), [] as Array[int], "still waiting for the report of its view")
	assert_eq(judge.pending_count(), 1)
	report(CLIENT, IN_REACH + SIDESTEP, CONTACT + REPORT_EVERY, view + REPORT_EVERY)
	judge.process(view + wait - SOON)
	assert_eq(bitten(), [] as Array[int], "the dodge it saw, though its report came late")
	assert_eq(judge.pending_count(), 0)


func test_the_hosts_own_player_is_judged_at_once_where_it_stands() -> void:
	var player: Player = add_player(NetManager.HOST_PEER_ID, IN_REACH)
	bite()
	assert_eq(bitten(), [NetManager.HOST_PEER_ID] as Array[int])
	assert_eq(judge.pending_count(), 0)
	health.blows.clear()
	player.free()
	add_player(NetManager.HOST_PEER_ID, IN_REACH + SIDESTEP)
	bite()
	assert_eq(bitten(), [] as Array[int], "a step aside, where it stands now")
	assert_eq(judge.pending_count(), 0)


func test_a_wall_between_the_head_and_the_victim_blocks_the_bite() -> void:
	add_wall(STAND_AT + Vector3(0.0, 0.85, -1.25), Vector3(2.0, 2.0, 0.05))
	await wait_physics_frames(2)
	add_player(NetManager.HOST_PEER_ID, IN_REACH)
	bite()
	assert_eq(bitten(), [] as Array[int])


## Its head reaches a metre past its body: nose to a wall it is through it.
func test_a_head_that_is_through_a_wall_bites_nobody_behind_it() -> void:
	add_player(NetManager.HOST_PEER_ID, IN_REACH)
	bite()
	assert_eq(bitten().size(), 1, "with no wall there")
	add_wall(STAND_AT + Vector3(0.0, 1.25, -0.85), Vector3(4.0, 2.5, HOUSE_WALL))
	await wait_physics_frames(2)
	bite()
	assert_eq(bitten().size(), 1, "with its trunk on one side of it and its head in it")


func test_players_down_or_protected_are_not_bitten() -> void:
	health.conditions[CLIENT] = PlayerCondition.Kind.DOWNED
	health.shielded[OTHER_CLIENT] = true
	for peer: int in [CLIENT, OTHER_CLIENT]:
		add_player(peer, IN_REACH)
		report(peer, IN_REACH, CONTACT - 0.5, CONTACT)
	bite()
	assert_eq(judge.pending_count(), 0, "no candidates to wait for")
	health.conditions.clear()
	health.shielded.clear()
	bite()
	assert_eq(judge.pending_count(), 1, "both open: it waits for their reports")
	health.conditions[CLIENT] = PlayerCondition.Kind.DOWNED
	health.shielded[OTHER_CLIENT] = true
	judge.process(CONTACT + LATER)
	assert_eq(bitten(), [] as Array[int])
	assert_eq(judge.pending_count(), 0, "down or protected meanwhile: nobody left to wait for")


func test_a_victim_who_leaves_while_the_bite_waits_is_passed_over() -> void:
	var player: Player = add_player(CLIENT, IN_REACH)
	bite()
	player.free()
	judge.process(CONTACT + POSE_AGE + lag.settings.strike_trail_wait)
	assert_eq(bitten(), [] as Array[int], "never heard from, and gone")
	assert_eq(judge.pending_count(), 0)


func test_only_the_nearest_of_two_victims_is_hit() -> void:
	var farther: Vector3 = IN_REACH + Vector3(0.3, 0.0, 0.0)
	add_player(CLIENT, farther)
	add_player(OTHER_CLIENT, IN_REACH)
	report(CLIENT, farther, CONTACT - 0.5, CONTACT + LATER)
	report(OTHER_CLIENT, IN_REACH, CONTACT - 0.5, CONTACT + LATER)
	bite()
	assert_eq(bitten(), [OTHER_CLIENT] as Array[int])


func test_a_victim_no_longer_open_when_the_bite_settles_gives_way_to_the_next() -> void:
	add_player(NetManager.HOST_PEER_ID, IN_REACH)
	var farther: Vector3 = IN_REACH + Vector3(0.3, 0.0, 0.0)
	add_player(CLIENT, farther)
	report(CLIENT, farther, CONTACT - 0.5, CONTACT)
	bite()
	health.shielded[NetManager.HOST_PEER_ID] = true
	report(CLIENT, farther, CONTACT + REPORT_EVERY, CONTACT + LATER)
	judge.process(CONTACT + LATER)
	assert_eq(bitten(), [CLIENT] as Array[int], "the host's player was protected meanwhile")


func test_forgetting_a_player_drops_their_waiting_bite() -> void:
	add_player(CLIENT, IN_REACH)
	report(CLIENT, IN_REACH, CONTACT - 0.5, CONTACT)
	bite()
	judge.forget_peer(CLIENT)
	report(CLIENT, IN_REACH, CONTACT + REPORT_EVERY, CONTACT + LATER)
	judge.process(CONTACT + LATER)
	assert_eq(bitten(), [] as Array[int])
	assert_eq(judge.pending_count(), 0)


func test_under_enemy_sync_it_judges_each_tick_and_forgets_with_it() -> void:
	var sync: EnemySync = EnemySync.new()
	sync.lag_compensation = lag
	add_child_autofree(sync)
	judge = StrikeJudge.new()
	judge.player_health = health
	sync.add_child(judge)
	# The other client, never heard from, would be judged where it is drawn,
	# squarer in the bite, had it not been forgotten.
	var farther: Vector3 = IN_REACH + Vector3(0.3, 0.0, 0.0)
	add_player(CLIENT, farther)
	add_player(OTHER_CLIENT, IN_REACH)
	report(CLIENT, farther, CONTACT - 0.5, CONTACT)
	bite()
	sync.forget_peer(OTHER_CLIENT)
	lag.now = CONTACT + POSE_AGE + lag.settings.strike_trail_wait
	await wait_physics_frames(2)
	assert_eq(bitten(), [CLIENT] as Array[int], "its EnemySync's trails, and its own ticks")
	assert_eq(judge.pending_count(), 0)


func test_the_victim_capsule_is_the_player_collider() -> void:
	var player: Player = autofree(PLAYER_SCENE.instantiate())
	var collider: CollisionShape3D = player.get_node(^"CollisionShape3D")
	var capsule: CapsuleShape3D = collider.shape as CapsuleShape3D
	assert_not_null(capsule)
	# The shape keeps its radius in single precision.
	assert_almost_eq(capsule.radius, MonsterFixtures.ashmaw().victim_capsule_radius, 1e-6)
	assert_almost_eq(capsule.radius, monster.archetype.victim_capsule_radius, 1e-6)
