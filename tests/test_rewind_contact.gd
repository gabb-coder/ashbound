extends RewindCase
## RewindCheck once the round has met the claimed zone: what it crossed on
## the way (a stronger zone, another mover, a wall) and when it got there.

## A weaker body-zone hitbox beside the body, close enough that a round
## through either centre is within reach of the other: its multiplier, radius
## (m) and offset from the body (m).
const LIMB_MULTIPLIER: float = 0.5
const LIMB_RADIUS: float = 0.2
const LIMB_SPACING: Vector3 = Vector3(0.35, 0.0, 0.0)
## How far off the round's line a head centre sits that the round only comes
## within reach of (beyond its 0.2 m radius, inside radius plus the 0.25 m
## rewound tolerance), and a body centre the round truly passes through, m.
const NEAR_MISS: float = 0.3
const GRAZE: float = 0.45
## How far further on than the head a body centre on the round's line sits:
## past zone_slack, but the round goes into it before it passes the head, m.
const BODY_BEHIND: float = 0.35
## How far past the end of the round's first flight step a hitbox's centre
## sits: beyond the head's radius, inside zone_slack, m.
const PAST_STEP_END: float = 0.25


func test_5_a_stronger_zone_behind_a_weaker_one_is_refused() -> void:
	var head: Vector3 = Vector3(0.0, 1.6, -DISTANCE)
	var radii: PackedFloat32Array = PackedFloat32Array([BODY_RADIUS, HEAD_RADIUS])
	var fired: float = NOW - CLAIM_AGE
	var body_first: PositionHistory = _still(
		PackedVector3Array([head + Vector3.BACK * 0.5, head]), radii
	)
	_assert_verdict(_context(body_first, head, fired), HitValidator.Verdict.WRONG_ZONE)
	var tolerance: float = SETTINGS.zone_order_tolerance
	var in_front: Vector3 = head + Vector3.BACK * 0.5
	var grazed: PositionHistory = _still(
		PackedVector3Array([in_front + Vector3.DOWN * (BODY_RADIUS - tolerance * 0.5), head]), radii
	)
	_assert_verdict(
		_context(grazed, head, fired), HitValidator.Verdict.ACCEPTED, "grazed within the tolerance"
	)
	var gone_into: PositionHistory = _still(
		PackedVector3Array([in_front + Vector3.DOWN * (BODY_RADIUS - tolerance * 2.0), head]), radii
	)
	_assert_verdict(_context(gone_into, head, fired), HitValidator.Verdict.WRONG_ZONE, "gone into")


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


## A claimed zone the round only came within reach of gives way to a weaker
## one the round went into beside it, went into first with its centre
## further on, or went into well after: a body hit is not a head hit, as on
## a monster a head or chest hit is not a throat hit. A near miss that met
## nothing else leaves the claim standing.
func test_a_weaker_zone_truly_crossed_beside_a_claimed_one_only_reached_is_refused() -> void:
	var line: Vector3 = Vector3(0.0, 1.6, -DISTANCE)
	var head: Vector3 = line + Vector3.UP * NEAR_MISS
	var grazed: Vector3 = line + Vector3.DOWN * GRAZE
	var radii: PackedFloat32Array = PackedFloat32Array([BODY_RADIUS, HEAD_RADIUS])
	var fired: float = NOW - CLAIM_AGE
	var beside: PositionHistory = _still(PackedVector3Array([grazed, head]), radii)
	_assert_verdict(_context(beside, line, fired), HitValidator.Verdict.WRONG_ZONE)
	var clear: Vector3 = line + Vector3.DOWN * (BODY_RADIUS + NEAR_MISS)
	var nothing_met: PositionHistory = _still(PackedVector3Array([clear, head]), radii)
	_assert_verdict(_context(nothing_met, line, fired), HitValidator.Verdict.ACCEPTED, "a near miss")
	var deeper: Vector3 = line + Vector3.FORWARD * BODY_BEHIND
	var body_deeper: PositionHistory = _still(PackedVector3Array([deeper, head]), radii)
	_assert_verdict(_context(body_deeper, line, fired), HitValidator.Verdict.WRONG_ZONE, "gone in")
	var behind: Vector3 = grazed + Vector3.FORWARD * (SETTINGS.zone_slack + NEAR_MISS)
	var body_behind: PositionHistory = _still(PackedVector3Array([behind, head]), radii)
	_assert_verdict(
		_context(body_behind, line, fired), HitValidator.Verdict.WRONG_ZONE, "gone into well after"
	)
	var met: Vector3 = line + Vector3.UP * (HEAD_RADIUS * 0.5)
	var both: PositionHistory = _still(PackedVector3Array([grazed, met]), radii)
	var judgement: HitValidator.Judgement = _assert_verdict(
		_context(both, line, fired), HitValidator.Verdict.ACCEPTED, "the claimed zone was met too"
	)
	assert_eq(judgement.hitbox, _head)


## Where a flight step ends does not change the verdict: a claimed zone
## truly met just past the end of the step that first comes within reach of
## it is met, and one only reached there still gives way to a weaker zone
## the round truly crosses beside it early in the next step.
func test_a_step_ending_just_short_of_the_claimed_zone_changes_nothing() -> void:
	var ahead: Vector3 = Vector3.FORWARD
	var flight: Ballistics = Ballistics.new(ahead, RIFLE)
	var step_end: Vector3 = EYE + flight.offset_at(Ballistics.STEP_SECONDS)
	var past_it: Vector3 = step_end + ahead * PAST_STEP_END
	var radii: PackedFloat32Array = PackedFloat32Array([BODY_RADIUS, HEAD_RADIUS])
	var aim: Vector3 = EYE + ahead * DISTANCE
	var fired: float = NOW - CLAIM_AGE
	var body: Vector3 = past_it + Vector3.DOWN * GRAZE
	var met: Vector3 = past_it + Vector3.UP * (HEAD_RADIUS * 0.5)
	var truly: PositionHistory = _still(PackedVector3Array([body, met]), radii)
	var judgement: HitValidator.Judgement = _assert_verdict(
		_context(truly, aim, fired), HitValidator.Verdict.ACCEPTED, "met past the step's end"
	)
	assert_eq(judgement.hitbox, _head)
	var reached: Vector3 = past_it + Vector3.UP * NEAR_MISS
	var only_reached: PositionHistory = _still(PackedVector3Array([body, reached]), radii)
	_assert_verdict(
		_context(only_reached, aim, fired), HitValidator.Verdict.WRONG_ZONE, "the next step's body"
	)
