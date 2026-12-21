extends RewindCase
## RewindCheck once the round has met the claimed zone: what it crossed on
## the way (a stronger zone, another mover, a wall) and when it got there.

## A weaker body-zone hitbox beside the body, close enough that a round
## through either centre is within reach of the other: its multiplier, radius
## (m) and offset from the body (m).
const LIMB_MULTIPLIER: float = 0.5
const LIMB_RADIUS: float = 0.2
const LIMB_SPACING: Vector3 = Vector3(0.35, 0.0, 0.0)


func test_5_a_stronger_zone_behind_a_weaker_one_is_refused() -> void:
	var head: Vector3 = Vector3(0.0, 1.6, -DISTANCE)
	var radii: PackedFloat32Array = PackedFloat32Array([BODY_RADIUS, HEAD_RADIUS])
	var fired: float = NOW - CLAIM_AGE
	var body_first: PositionHistory = _still(
		PackedVector3Array([head + Vector3.BACK * 0.5, head]), radii
	)
	_assert_verdict(_context(body_first, head, fired), HitValidator.Verdict.WRONG_ZONE)
	var body_just_before: PositionHistory = _still(
		PackedVector3Array([head + Vector3.BACK * 0.2, head]), radii
	)
	_assert_verdict(
		_context(body_just_before, head, fired), HitValidator.Verdict.ACCEPTED, "within zone_slack"
	)


func test_5_claiming_a_weaker_zone_behind_a_stronger_one_is_accepted() -> void:
	var body: Vector3 = Vector3(0.0, 1.6, -DISTANCE)
	var head_first: PositionHistory = _still(
		PackedVector3Array([body, body + Vector3.BACK * 0.5]),
		PackedFloat32Array([BODY_RADIUS, HEAD_RADIUS]),
	)
	var context: ClaimContext = _context(head_first, body, NOW - CLAIM_AGE, POSE_AGE, &"body")
	assert_eq(_assert_verdict(context, HitValidator.Verdict.ACCEPTED).hitbox, _body)
	context.others = [head_first]
	_assert_verdict(context, HitValidator.Verdict.ACCEPTED, "a target never shields itself")


func test_6_another_mover_crossed_first_shields_the_target() -> void:
	var head: Vector3 = Vector3(0.0, 1.6, -DISTANCE)
	var context: ClaimContext = _context(_head_on_the_line(), head, NOW - CLAIM_AGE)
	_assert_verdict(context, HitValidator.Verdict.ACCEPTED, "nothing in the way")
	context.others = [_mover_at(head + Vector3.BACK * 0.5)]
	_assert_verdict(context, HitValidator.Verdict.SHIELDED)
	context.others = [
		_mover_at(head + Vector3(2.0, 0.0, 0.5)), _mover_at(head + Vector3.FORWARD * 0.5)
	]
	_assert_verdict(context, HitValidator.Verdict.ACCEPTED, "beside the line, or behind the target")
	var crowd: Array[PositionHistory] = []
	for index: int in SETTINGS.max_shield_candidates:
		crowd.append(_mover_at(head + Vector3(3.0, 0.0, 0.0)))
	crowd.append(_mover_at(head + Vector3.BACK * 0.5))
	context.others = crowd
	_assert_verdict(context, HitValidator.Verdict.ACCEPTED, "only max_shield_candidates are checked")


func test_7_a_wall_between_blocks_the_shot() -> void:
	var head: Vector3 = Vector3(0.0, 1.6, -DISTANCE)
	await _add_wall(DISTANCE + 3.0)
	var context: ClaimContext = _context(_head_on_the_line(), head, NOW - CLAIM_AGE)
	_assert_verdict(context, HitValidator.Verdict.ACCEPTED, "a wall behind the target")
	await _add_wall(DISTANCE * 0.5)
	_assert_verdict(context, HitValidator.Verdict.NO_LINE_OF_SIGHT)


func test_8_a_claim_sooner_than_the_round_could_arrive_is_refused() -> void:
	var far: float = 100.0
	var body: Vector3 = Vector3(0.0, 0.0, -far) + BODY_OFFSET
	var history: PositionHistory = _still(
		PackedVector3Array([body, Vector3(0.0, 0.0, -far) + HEAD_OFFSET]),
		PackedFloat32Array([BODY_RADIUS, HEAD_RADIUS]),
	)
	# The round takes over 0.1 s to fly 100 m.
	_assert_verdict(_context(history, body, NOW, POSE_AGE, &"body"), HitValidator.Verdict.TOO_EARLY)
	var flown: ClaimContext = _context(history, body, NOW - 0.05, POSE_AGE, &"body")
	_assert_verdict(flown, HitValidator.Verdict.ACCEPTED)


## The contact, whose multiplier damage takes, is the claimed zone's hitbox
## the round passed nearest, not the first or last of them within reach.
func test_the_contact_is_the_claimed_zone_hitbox_the_round_passed_nearest() -> void:
	var limb: Hitbox = _hitbox(&"body", LIMB_MULTIPLIER, LIMB_RADIUS, BODY_OFFSET + LIMB_SPACING)
	_body.get_parent().add_child(limb)
	var body: Vector3 = Vector3(0.0, 1.6, -DISTANCE)
	var history: PositionHistory = _still(
		PackedVector3Array([body, body + Vector3.UP, body + LIMB_SPACING]),
		PackedFloat32Array([BODY_RADIUS, HEAD_RADIUS, LIMB_RADIUS]),
	)
	var fired: float = NOW - CLAIM_AGE
	var at_body: ClaimContext = _context(history, body, fired, POSE_AGE, &"body")
	var met: Hitbox = _assert_verdict(at_body, HitValidator.Verdict.ACCEPTED).hitbox
	assert_eq(met, _body, "the limb is within reach too, and comes later")
	var at_limb: ClaimContext = _context(history, body + LIMB_SPACING, fired, POSE_AGE, &"body")
	met = _assert_verdict(at_limb, HitValidator.Verdict.ACCEPTED).hitbox
	assert_eq(met, limb, "the body is within reach too, and comes first")
