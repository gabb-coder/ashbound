extends GutTest
## ZoneOrder: whether a round went into a claimed sphere before any weaker
## one, allowing the pose a tolerance and the target's motion across the
## round's line. The round runs from the origin straight ahead (−z); sphere
## 0 is the claimed zone, sphere 1 a weaker one.

const SETTINGS: LagCompensationSettings = preload("res://src/net/default_lag_compensation.tres")
const AHEAD: Vector3 = Vector3.FORWARD
const CLAIMED: int = 0
const WEAKER: PackedInt32Array = [1]
const CLAIMED_RADIUS: float = 0.16
const WEAKER_RADIUS: float = 0.4
## How far down the line the claimed sphere's centre sits, m.
const DISTANCE: float = 10.0
## A weaker sphere this far nearer the muzzle than the claimed one is gone
## into first when the round passes through its edge, m.
const NEARER: float = 0.2
## A claimed sphere missed by this far beyond its radius needs a shift well
## past the tolerance to be gone into, m.
const WIDE: float = 0.1
## A target moving this far either way across the line while it is judged:
## enough to carry the claimed sphere onto the line, m.
const MOTION: float = 0.2
## How far behind the start of the line the muzzle was for a sphere between
## them, and where that sphere sits on the line, m.
const MUZZLE_BACK: float = 1.0
const BETWEEN: float = -0.5
## A drift a teleport could give the slack: far more than any run, m.
const TELEPORT: float = 100.0
const RUN_DRIFT: float = 0.325

var _tolerance: float = SETTINGS.zone_order_tolerance


func before_each() -> void:
	_tolerance = SETTINGS.zone_order_tolerance


func _stands(
	claimed_at: Vector3, weaker_at: Vector3, motion: Vector3 = Vector3.ZERO, back: float = 0.0
) -> bool:
	return ZoneOrder.stands(
		Vector3.ZERO, AHEAD, back, PackedVector3Array([claimed_at, weaker_at]),
		PackedFloat32Array([CLAIMED_RADIUS, WEAKER_RADIUS]), CLAIMED, WEAKER, _tolerance, motion,
	)


func test_a_claim_stands_when_the_round_goes_into_no_weaker_zone() -> void:
	var away: Vector3 = Vector3(0.0, 1.0, -DISTANCE)
	assert_true(_stands(Vector3(0.0, 0.0, -DISTANCE), away), "the claimed zone on the line")
	var missed: Vector3 = Vector3(0.0, CLAIMED_RADIUS + WIDE, -DISTANCE)
	assert_true(_stands(missed, away), "reach, not ZoneOrder, judges a claimed zone missed")


func test_the_zone_the_round_goes_into_first_decides() -> void:
	var on_line: Vector3 = Vector3(0.0, 0.0, -DISTANCE)
	var in_front: Vector3 = on_line + Vector3.BACK * (CLAIMED_RADIUS + WEAKER_RADIUS)
	assert_false(_stands(on_line, in_front), "the weaker zone first")
	var behind: Vector3 = on_line + Vector3.FORWARD * (CLAIMED_RADIUS + WEAKER_RADIUS)
	assert_true(_stands(on_line, behind), "the claimed zone first")


## A weaker zone gone into first only through its edge gives way to a
## claimed zone on the line if a shift within the tolerance clears it.
func test_a_weaker_zone_only_grazed_first_gives_way_within_the_tolerance() -> void:
	var claimed: Vector3 = Vector3(0.0, 0.0, -DISTANCE)
	var front: Vector3 = claimed + Vector3.BACK * NEARER
	var grazed: Vector3 = front + Vector3.DOWN * (WEAKER_RADIUS - _tolerance * 0.5)
	assert_true(_stands(claimed, grazed), "cleared by half the tolerance")
	var gone_in: Vector3 = front + Vector3.DOWN * (WEAKER_RADIUS - _tolerance * 2.0)
	assert_false(_stands(claimed, gone_in), "twice the tolerance into it")
	_tolerance = 0.0
	assert_false(_stands(claimed, grazed), "no tolerance at all")


## The round passes beside the claimed zone and goes into a weaker one
## further on: refused, however far on, unless the claimed zone is within
## the tolerance of the line.
func test_a_claimed_zone_missed_beside_a_weaker_one_gone_into_is_refused() -> void:
	var weaker: Vector3 = Vector3(0.0, -0.3, -DISTANCE - 0.3)
	var wide: Vector3 = Vector3(0.0, CLAIMED_RADIUS + WIDE, -DISTANCE)
	assert_false(_stands(wide, weaker), "missed by more than the tolerance")
	var much_later: Vector3 = weaker + Vector3.FORWARD * 2.0
	assert_false(_stands(wide, much_later), "gone into well after the claimed zone's nearest")
	var close: Vector3 = Vector3(0.0, CLAIMED_RADIUS + _tolerance * 0.5, -DISTANCE)
	assert_true(_stands(close, weaker), "missed by half the tolerance")


## The target's own motion widens the shifts tried, along it and across the
## line only.
func test_the_targets_motion_widens_the_shift_along_it() -> void:
	var claimed: Vector3 = Vector3(CLAIMED_RADIUS + WIDE, 0.0, -DISTANCE)
	var weaker: Vector3 = Vector3(-0.35, 0.0, -DISTANCE + 0.1)
	assert_false(_stands(claimed, weaker), "still")
	assert_true(_stands(claimed, weaker, Vector3.RIGHT * MOTION), "moving across the line")
	assert_true(_stands(claimed, weaker, Vector3.LEFT * MOTION), "either way along it")
	assert_false(_stands(claimed, weaker, AHEAD * MOTION), "moving along the line")
	assert_false(_stands(claimed, weaker, Vector3.UP * MOTION), "moving across it the other way")


## A weaker sphere wholly behind the muzzle does not count; one between the
## muzzle and the start of the line does.
func test_only_what_lies_past_the_muzzle_counts() -> void:
	var claimed: Vector3 = Vector3(0.0, 0.0, -DISTANCE)
	var near: Vector3 = Vector3(0.0, 0.0, -BETWEEN)
	assert_true(_stands(claimed, near), "behind the muzzle")
	assert_false(_stands(claimed, near, Vector3.ZERO, MUZZLE_BACK), "between muzzle and line")


func test_the_shifts_tried_along_a_motion_are_bounded() -> void:
	assert_eq(ZoneOrder.motion_steps(0.0, _tolerance), 0, "no motion")
	var run: int = ZoneOrder.motion_steps(RUN_DRIFT, _tolerance)
	assert_between(run, 1, ZoneOrder.MAX_MOTION_STEPS, "a running target")
	assert_eq(ZoneOrder.motion_steps(TELEPORT, _tolerance), ZoneOrder.MAX_MOTION_STEPS, "a jump")
	var fine: int = ZoneOrder.motion_steps(RUN_DRIFT, 0.0)
	assert_eq(fine, ZoneOrder.MAX_MOTION_STEPS, "no tolerance still has a spacing")
	assert_eq(ZoneOrder.motion_steps(ZoneOrder.MIN_MOTION_SPACING * 0.5, 0.0), 1)
