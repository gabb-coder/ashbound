extends RewindCase
## RewindCheck against a target moving through its history: where and when
## the round met it (its accepted judgement says when, met_at), how far back
## it may look, and what the history holds.


func test_1_a_claim_on_the_pose_the_shooter_saw_is_accepted_with_its_hitbox() -> void:
	var fired: float = NOW - CLAIM_AGE
	var aim: Vector3 = _drawn_head(fired, POSE_AGE, WALK_SPEED)
	var judgement: HitValidator.Judgement = _assert_verdict(
		_context(_moving(WALK_SPEED), aim, fired), HitValidator.Verdict.ACCEPTED
	)
	assert_eq(judgement.hitbox, _head)
	assert_gt(aim.distance_to(_root_at(NOW, WALK_SPEED) + HEAD_OFFSET), 2.0, "far from it now")
	# When the round met the pose: fired, plus its flight, less the pose age.
	var met: float = fired + DISTANCE / RIFLE.muzzle_velocity - POSE_AGE
	assert_almost_eq(judgement.met_at, met, TICK, "met the pose the shooter saw then")


func test_2_the_same_claim_with_a_shorter_pose_age_misses() -> void:
	var fired: float = NOW - CLAIM_AGE
	var aim: Vector3 = _drawn_head(fired, POSE_AGE, WALK_SPEED)
	_assert_verdict(_context(_moving(WALK_SPEED), aim, fired, 0.05), HitValidator.Verdict.OFF_AIM)


func test_3_aim_a_metre_ahead_of_the_drawn_pose_misses() -> void:
	var fired: float = NOW - CLAIM_AGE
	var aim: Vector3 = _drawn_head(fired, POSE_AGE, WALK_SPEED) + Vector3.RIGHT
	_assert_verdict(_context(_moving(WALK_SPEED), aim, fired), HitValidator.Verdict.OFF_AIM)


func test_4_rewinding_further_than_the_bound_is_refused() -> void:
	var flight: float = DISTANCE / RIFLE.muzzle_velocity
	for rewind: float in [1.05, 0.95]:
		var fired: float = NOW - rewind - flight + POSE_AGE
		var aim: Vector3 = _drawn_head(fired, POSE_AGE, WALK_SPEED)
		var expected: HitValidator.Verdict = HitValidator.Verdict.ACCEPTED
		if rewind > SETTINGS.max_rewind_seconds:
			expected = HitValidator.Verdict.REWIND_TOO_FAR
		_assert_verdict(_context(_moving(WALK_SPEED), aim, fired), expected, "now − r_c = %s" % rewind)


func test_4_a_round_fired_long_ago_is_refused_before_any_geometry() -> void:
	var behind: Vector3 = EYE + Vector3.BACK
	var stale: ClaimContext = _context(_moving(WALK_SPEED), behind, NOW - 1.5)
	_assert_verdict(stale, HitValidator.Verdict.REWIND_TOO_FAR)
	var fresh: ClaimContext = _context(_moving(WALK_SPEED), behind, NOW - CLAIM_AGE)
	_assert_verdict(fresh, HitValidator.Verdict.OFF_AIM, "the same aim, fired recently")


func test_9_a_target_younger_than_the_rewind_is_judged_at_its_first_pose() -> void:
	var history: PositionHistory = _moving(WALK_SPEED, TICKS_PER_SECOND, NOW - 0.2)
	var first: Vector3 = _root_at(NOW - 0.2, WALK_SPEED) + HEAD_OFFSET
	var newest: Vector3 = _root_at(NOW, WALK_SPEED) + HEAD_OFFSET
	var fired: float = NOW - 0.06
	_assert_verdict(_context(history, first, fired), HitValidator.Verdict.ACCEPTED)
	_assert_verdict(_context(history, newest, fired), HitValidator.Verdict.OFF_AIM, "not the newest")


func test_10_an_origin_shift_between_record_and_judge_changes_nothing() -> void:
	var fired: float = NOW - CLAIM_AGE
	var aim: Vector3 = _drawn_head(fired, POSE_AGE, WALK_SPEED)
	var history: PositionHistory = _moving(WALK_SPEED)
	var honest: ClaimContext = _context(history, aim, fired)
	var high: ClaimContext = _context(history, aim + Vector3.UP, fired)
	var head: Vector3 = Vector3(0.0, 1.6, -DISTANCE)
	var shielded: ClaimContext = _context(_head_on_the_line(), head, fired)
	shielded.others = [_mover_at(head + Vector3.BACK * 0.5)]
	WorldOrigin.offset = Vector3i(600, 0, 0)
	assert_eq(_assert_verdict(honest, HitValidator.Verdict.ACCEPTED).hitbox, _head)
	_assert_verdict(high, HitValidator.Verdict.OFF_AIM)
	_assert_verdict(shielded, HitValidator.Verdict.SHIELDED, "other movers' poses move too")


func test_11_a_lunging_target_with_a_small_pose_age_error_is_accepted() -> void:
	var history: PositionHistory = _moving(LUNGE_SPEED)
	var fired: float = NOW - CLAIM_AGE
	var drawn: Vector3 = _drawn_head(fired, POSE_AGE + 0.02, LUNGE_SPEED)
	_assert_verdict(_context(history, drawn, fired), HitValidator.Verdict.ACCEPTED)


func test_11_velocity_slack_covers_a_full_window_of_error_on_a_lunge() -> void:
	# With the pose age a whole window off and the round at the trailing edge
	# of the drawn head, the rewound head is 0.51 m away: beyond radius and
	# tolerance (0.45 m), within them plus half the distance moved across the
	# window (0.32 m).
	var history: PositionHistory = _moving(
		LUNGE_SPEED, TICKS_PER_SECOND, NOW - FULL_HISTORY, STEP_START_DISTANCE
	)
	var fired: float = NOW - CLAIM_AGE
	var late_by: float = POSE_AGE + SETTINGS.rewind_window_seconds
	var drawn: Vector3 = _drawn_head(fired, late_by, LUNGE_SPEED, STEP_START_DISTANCE)
	var context: ClaimContext = _context(history, drawn + Vector3.LEFT * HEAD_RADIUS, fired)
	_assert_verdict(context, HitValidator.Verdict.ACCEPTED)
	var no_slack: LagCompensationSettings = SETTINGS.duplicate()
	no_slack.rewind_window_seconds = 0.001
	context.settings = no_slack
	_assert_verdict(context, HitValidator.Verdict.OFF_AIM, "without velocity slack")


func test_12_a_history_recorded_at_thirty_hertz_is_interpolated() -> void:
	# The round meets the target 0.8 of the way from one 30 Hz entry to the
	# next, aimed 0.6 m ahead of the head: inside the 0.65 m reach only if the
	# pose between the two entries is interpolated, not taken from the older.
	var rate: float = 30.0
	var rewound: float = NOW - 16.2 / rate
	var fired: float = rewound - Ballistics.STEP_SECONDS + POSE_AGE
	var history: PositionHistory = _moving(WALK_SPEED, rate, NOW - 1.0, STEP_START_DISTANCE)
	var drawn: Vector3 = _drawn_head(fired, POSE_AGE, WALK_SPEED, STEP_START_DISTANCE)
	var judgement: HitValidator.Judgement = _assert_verdict(
		_context(history, drawn + Vector3.RIGHT * 0.6, fired), HitValidator.Verdict.ACCEPTED
	)
	assert_eq(judgement.hitbox, _head)
	_assert_verdict(
		_context(history, drawn + Vector3.RIGHT * 0.7, fired), HitValidator.Verdict.OFF_AIM,
		"and no further",
	)


func test_a_target_beyond_the_weapons_range_is_out_of_range() -> void:
	var far: Vector3 = Vector3(0.0, 1.6, -(RIFLE.max_range + 20.0))
	var history: PositionHistory = _still(
		PackedVector3Array([far + Vector3.DOWN, far]), PackedFloat32Array([BODY_RADIUS, HEAD_RADIUS])
	)
	_assert_verdict(_context(history, far, NOW - CLAIM_AGE), HitValidator.Verdict.OUT_OF_RANGE)
