extends GutTest
## The monster's movement model on its own: no scene, no physics body.

const DELTA: float = 1.0 / 60.0
const SECOND: int = 60
const TOLERANCE: float = 0.0001
const SPEED_TOLERANCE: float = 0.001
## Tick rates, Hz, that must move the monster the same.
const RATES: Array[int] = [30, 60, 144]
## How closely they must agree after a whole leg: 144 Hz is cut into
## shorter slices than 30 and 60 Hz, and lands about 0.002 m/s, 0.05° and
## 0.004 m from them; these leave a margin of five or more.
const SAME_VELOCITY: Vector3 = Vector3(0.01, 0.01, 0.01)
const SAME_FACING: float = 0.5 * PI / 180.0
const SAME_PLACE: Vector3 = Vector3(0.02, 0.02, 0.02)
## 0.05°, in radians.
const ANGLE_TOLERANCE: float = 0.05 * PI / 180.0

var _archetype: MonsterArchetype
var _motor: MonsterMotor


func before_each() -> void:
	_archetype = MonsterFixtures.ashmaw()
	_motor = MonsterMotor.new(_archetype)


func _flat_speed(velocity: Vector3) -> float:
	return Vector2(velocity.x, velocity.z).length()


## Steps `seconds` with a fixed wish at `delta` per tick, from `velocity`.
func _run(
	velocity: Vector3, wish: Vector3, facing: float, seconds: float, delta: float = DELTA
) -> Vector3:
	for _tick: int in roundi(seconds / delta):
		velocity = _motor.step(velocity, wish, facing, delta)
	return velocity


func _slip(velocity: Vector3) -> float:
	return absf(MonsterMotor.forward_of(_motor.facing).signed_angle_to(velocity, Vector3.UP))


func test_builds_speed_at_the_acceleration() -> void:
	var wish: Vector3 = Vector3.FORWARD * _archetype.run_speed
	var velocity: Vector3 = _run(Vector3.ZERO, wish, 0.0, 0.5)
	var expected: Vector3 = Vector3.FORWARD * 0.5 * _archetype.acceleration
	assert_almost_eq(velocity, expected, Vector3.ONE * TOLERANCE)
	var one: Vector3 = _motor.step(velocity, wish, 0.0, DELTA)
	var gain: float = _flat_speed(one) - _flat_speed(velocity)
	assert_almost_eq(gain, _archetype.acceleration * DELTA, TOLERANCE)


func test_settles_at_the_wished_speed_without_overshoot() -> void:
	var wish: Vector3 = Vector3.FORWARD * _archetype.run_speed
	var velocity: Vector3 = Vector3.ZERO
	var fastest: float = 0.0
	for _tick: int in 3 * SECOND:
		velocity = _motor.step(velocity, wish, 0.0, DELTA)
		fastest = maxf(fastest, _flat_speed(velocity))
	assert_almost_eq(velocity, wish, Vector3.ONE * TOLERANCE)
	assert_almost_eq(fastest, _archetype.run_speed, TOLERANCE, "never faster than asked")


func test_sheds_speed_at_the_braking_rate() -> void:
	var running: Vector3 = Vector3.FORWARD * _archetype.run_speed
	var velocity: Vector3 = _run(running, Vector3.ZERO, 0.0, 0.5)
	var expected: float = _archetype.run_speed - 0.5 * _archetype.braking
	assert_almost_eq(_flat_speed(velocity), expected, SPEED_TOLERANCE)
	var stop_seconds: float = _archetype.run_speed / _archetype.braking
	velocity = _run(running, Vector3.ZERO, 0.0, stop_seconds + DELTA)
	assert_eq(velocity, Vector3.ZERO, "comes to a stop and stays there")


func test_slowing_to_a_lower_speed_brakes() -> void:
	var running: Vector3 = Vector3.FORWARD * _archetype.run_speed
	var wish: Vector3 = Vector3.FORWARD * _archetype.stalk_speed
	var velocity: Vector3 = _run(running, wish, 0.0, 0.2)
	var expected: float = _archetype.run_speed - 0.2 * _archetype.braking
	assert_almost_eq(_flat_speed(velocity), expected, SPEED_TOLERANCE)
	velocity = _run(velocity, wish, 0.0, 1.0)
	assert_almost_eq(velocity, wish, Vector3.ONE * TOLERANCE)


func test_acceleration_and_braking_follow_the_archetype() -> void:
	_archetype.acceleration = 2.0
	_archetype.braking = 4.0
	var built: Vector3 = _run(Vector3.ZERO, Vector3.FORWARD * 6.0, 0.0, 1.0)
	assert_almost_eq(_flat_speed(built), 2.0, SPEED_TOLERANCE)
	var shed: Vector3 = _run(Vector3.FORWARD * 6.0, Vector3.ZERO, 0.0, 1.0)
	assert_almost_eq(_flat_speed(shed), 2.0, SPEED_TOLERANCE)


func test_turns_at_the_slow_rate_from_a_standstill() -> void:
	var left: float = deg_to_rad(90.0)
	_run(Vector3.ZERO, Vector3.ZERO, left, 0.25)
	assert_almost_eq(_motor.facing, deg_to_rad(_archetype.turn_rate_slow * 0.25), ANGLE_TOLERANCE)
	_run(Vector3.ZERO, Vector3.ZERO, left, 1.0)
	assert_almost_eq(_motor.facing, left, ANGLE_TOLERANCE, "stops at the wish, no overshoot")


func test_turns_at_the_fast_rate_above_fast_turn_speed() -> void:
	var running: Vector3 = Vector3.FORWARD * _archetype.run_speed
	var velocity: Vector3 = _run(running, running, deg_to_rad(20.0), 0.1)
	assert_almost_eq(_motor.facing, deg_to_rad(_archetype.turn_rate_fast * 0.1), ANGLE_TOLERANCE)
	assert_almost_eq(velocity, running, Vector3.ONE * TOLERANCE, "inside the slip: travel holds")
	before_each()
	var trotting: Vector3 = Vector3.FORWARD * (_archetype.fast_turn_speed - 0.5)
	_run(trotting, trotting, deg_to_rad(20.0), 0.1)
	assert_almost_eq(_motor.facing, deg_to_rad(_archetype.turn_rate_slow * 0.1), ANGLE_TOLERANCE)


func test_turn_rate_cap_holds_a_skidding_turn_down() -> void:
	for _tick: int in roundi(0.25 / DELTA):
		_motor.step(Vector3.ZERO, Vector3.ZERO, PI / 2.0, DELTA, _archetype.recover_turn_rate)
	var expected: float = deg_to_rad(_archetype.recover_turn_rate * 0.25)
	assert_almost_eq(_motor.facing, expected, ANGLE_TOLERANCE)


func test_turns_the_short_way_round() -> void:
	_motor.facing = deg_to_rad(170.0)
	_run(Vector3.ZERO, Vector3.ZERO, deg_to_rad(-170.0), 0.05)
	assert_almost_eq(
		_motor.facing, wrapf(deg_to_rad(170.0 + _archetype.turn_rate_slow * 0.05), -PI, PI),
		ANGLE_TOLERANCE, "through 180°, not back through 0°"
	)


func test_travel_never_slips_further_than_the_limit() -> void:
	var limit: float = deg_to_rad(_archetype.max_side_slip) + ANGLE_TOLERANCE
	var velocity: Vector3 = Vector3.FORWARD * _archetype.run_speed
	var right: Vector3 = Vector3.RIGHT * _archetype.run_speed
	var worst: float = 0.0
	for _tick: int in 3 * SECOND:
		velocity = _motor.step(velocity, right, MonsterMotor.yaw_of(right), DELTA)
		worst = maxf(worst, _slip(velocity))
	assert_lt(worst, limit, "worst slip %.1f°" % rad_to_deg(worst))
	assert_almost_eq(velocity, right, Vector3.ONE * SPEED_TOLERANCE, "gets there")
	assert_almost_eq(_motor.facing, MonsterMotor.yaw_of(right), ANGLE_TOLERANCE)


func test_a_hard_turn_at_a_run_carries_the_travel_round() -> void:
	# Circling at a run, the wish always a little ahead of the turning body:
	# bending the travel that fast takes more than braking alone can give, so
	# the feet have to carry it round with the body.
	var limit: float = deg_to_rad(_archetype.max_side_slip) + ANGLE_TOLERANCE
	var lead: float = deg_to_rad(30.0)
	var velocity: Vector3 = Vector3.FORWARD * _archetype.run_speed
	var worst: float = 0.0
	var slowest: float = INF
	for _tick: int in 2 * SECOND:
		var aim: float = _motor.facing + lead
		var wish: Vector3 = MonsterMotor.forward_of(aim) * _archetype.run_speed
		velocity = _motor.step(velocity, wish, aim, DELTA)
		worst = maxf(worst, _slip(velocity))
		slowest = minf(slowest, _flat_speed(velocity))
	assert_lt(worst, limit, "worst slip %.1f°" % rad_to_deg(worst))
	assert_gt(slowest, _archetype.fast_turn_speed, "keeps running through the turn")


func test_a_wish_beyond_the_slip_is_taken_along_its_edge() -> void:
	var limit: float = deg_to_rad(_archetype.max_side_slip)
	var wish: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(60.0)) * 4.0
	var velocity: Vector3 = _run(Vector3.ZERO, wish, 0.0, 2.0)
	var edge: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, limit)
	assert_almost_eq(velocity, edge * wish.dot(edge), Vector3.ONE * TOLERANCE)
	assert_almost_eq(_motor.facing, 0.0, ANGLE_TOLERANCE, "faces where it was told")


func test_a_wish_behind_brakes_and_turns_rather_than_reverses() -> void:
	var velocity: Vector3 = Vector3.FORWARD * 4.0
	var back: Vector3 = Vector3.BACK * 4.0
	var lowest: float = INF
	var worst_step: float = 0.0
	var rate_limit: float = maxf(_archetype.acceleration, _archetype.braking) * DELTA
	var turn_limit: float = deg_to_rad(_archetype.turn_rate_slow) * DELTA
	for _tick: int in 3 * SECOND:
		var next: Vector3 = _motor.step(velocity, back, MonsterMotor.yaw_of(back), DELTA)
		# Beyond the rates, only the carry round may bend it, as far as the
		# body turned.
		var carried: float = _flat_speed(velocity) * turn_limit
		worst_step = maxf(worst_step, (next - velocity).length() - carried)
		velocity = next
		lowest = minf(lowest, _flat_speed(velocity))
	assert_lt(worst_step, rate_limit + TOLERANCE, "no step changes velocity faster than the rates")
	assert_lt(lowest, 4.0 * cos(deg_to_rad(_archetype.max_side_slip)), "sheds speed to turn")
	assert_almost_eq(velocity, back, Vector3.ONE * SPEED_TOLERANCE, "runs the other way in the end")


func test_a_shove_from_outside_is_braked_not_snapped_into_line() -> void:
	var shove: Vector3 = Vector3.RIGHT * 3.0
	var velocity: Vector3 = _motor.step(shove, Vector3.ZERO, 0.0, DELTA)
	var braked: Vector3 = Vector3.RIGHT * (3.0 - _archetype.braking * DELTA)
	assert_almost_eq(velocity, braked, Vector3.ONE * TOLERANCE, "slowed along its own line")
	velocity = _run(velocity, Vector3.ZERO, 0.0, 1.0)
	assert_eq(velocity, Vector3.ZERO)


func test_vertical_speed_is_left_to_the_body() -> void:
	var falling: Vector3 = Vector3(0.0, -5.0, -1.0)
	var velocity: Vector3 = _motor.step(falling, Vector3(0.0, 9.0, -1.0), 0.0, DELTA)
	assert_eq(velocity.y, 0.0, "nothing vertical comes back")
	assert_almost_eq(velocity.z, -1.0, TOLERANCE, "the wish's height is ignored")


func test_bad_numbers_are_ignored() -> void:
	var velocity: Vector3 = Vector3.FORWARD * 2.0
	var expected: Vector3 = Vector3.FORWARD * (2.0 - _archetype.braking * DELTA)
	for wish: Vector3 in [Vector3(NAN, 0.0, 1.0), Vector3(INF, 0.0, 0.0), Vector3(0.0, 0.0, -INF)]:
		var braked: Vector3 = _motor.step(velocity, wish, NAN, DELTA)
		assert_almost_eq(braked, expected, Vector3.ONE * TOLERANCE, "%s is no wish" % wish)
	assert_eq(_motor.facing, 0.0, "an unknown facing is held")
	assert_eq(_motor.step(velocity, Vector3.ZERO, 0.0, 0.0), velocity, "no time, no change")
	assert_eq(_motor.step(Vector3(INF, 0.0, 0.0), Vector3.ZERO, 0.0, DELTA), Vector3.ZERO)


func test_motion_is_the_same_at_30_60_and_144_hz() -> void:
	# Run to 120° left, then trot off right, then stop facing ahead. The wish
	# changes only on whole seconds, which every rate lands on.
	var legs: Array[Array] = [
		[Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(120.0)) * _archetype.run_speed, 1.0],
		[Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(-45.0)) * _archetype.stalk_speed, 1.0],
		[Vector3.ZERO, 1.0],
	]
	var results: Array[Array] = []
	for rate: int in RATES:
		results.append(_travel(legs, 1.0 / rate))
	var reference: Array = results[1]
	for index: int in RATES.size():
		var result: Array = results[index]
		for leg: int in legs.size():
			var at: Array = result[leg]
			var ref: Array = reference[leg]
			var why: String = "%d Hz, after leg %d" % [RATES[index], leg]
			assert_almost_eq(at[0] as Vector3, ref[0] as Vector3, SAME_VELOCITY, why + ": velocity")
			assert_almost_eq(at[1] as float, ref[1] as float, SAME_FACING, why + ": facing")
			assert_almost_eq(at[2] as Vector3, ref[2] as Vector3, SAME_PLACE, why + ": place")


## Drives a fresh motor through `legs` ([wish, seconds] each) at `delta`, and
## returns [velocity, facing, position] at the end of each leg. Position is
## the integral of velocity, taken over each tick as the mean of its start and
## end, so it is the path itself and not one tick rate's sampling of it.
func _travel(legs: Array[Array], delta: float) -> Array[Array]:
	var motor: MonsterMotor = MonsterMotor.new(_archetype)
	var velocity: Vector3 = Vector3.ZERO
	var position: Vector3 = Vector3.ZERO
	var marks: Array[Array] = []
	for leg: Array in legs:
		var wish: Vector3 = leg[0]
		var aim: float = MonsterMotor.yaw_of(wish) if not wish.is_zero_approx() else 0.0
		for _tick: int in roundi(leg[1] / delta):
			var next: Vector3 = motor.step(velocity, wish, aim, delta)
			position += (velocity + next) * 0.5 * delta
			velocity = next
		marks.append([velocity, motor.facing, position])
	return marks


func test_yaw_and_forward_agree() -> void:
	for degrees: float in [0.0, 30.0, 90.0, -120.0, 179.0]:
		var yaw: float = deg_to_rad(degrees)
		assert_almost_eq(MonsterMotor.yaw_of(MonsterMotor.forward_of(yaw)), yaw, TOLERANCE)
	assert_almost_eq(MonsterMotor.forward_of(0.0), Vector3.FORWARD, Vector3.ONE * TOLERANCE)
	assert_almost_eq(MonsterMotor.forward_of(PI / 2.0), Vector3.LEFT, Vector3.ONE * TOLERANCE)


func test_lunge_peaks_at_6_28_m_s_halfway() -> void:
	var lunge: MonsterAttack = _archetype.attacks[MonsterFixtures.LUNGE]
	assert_almost_eq(MonsterMotor.lunge_velocity(lunge, lunge.travel_seconds / 2.0), 6.28, 0.005)
	var fastest: float = 0.0
	for millisecond: int in 600:
		fastest = maxf(fastest, MonsterMotor.lunge_velocity(lunge, millisecond * 0.001))
	assert_almost_eq(fastest, PI * 1.8 / (2.0 * 0.45), 0.001)


func test_lunge_covers_1_8_m_and_1_06_m_by_the_contact() -> void:
	var lunge: MonsterAttack = _archetype.attacks[MonsterFixtures.LUNGE]
	assert_almost_eq(MonsterMotor.lunge_distance(lunge, lunge.travel_seconds), 1.8, TOLERANCE)
	assert_almost_eq(MonsterMotor.lunge_distance(lunge, 5.0), 1.8, TOLERANCE, "and no further")
	assert_almost_eq(MonsterMotor.lunge_distance(lunge, lunge.contact_at), 1.06, 0.005)
	var summed: float = 0.0
	var step: float = 0.0001
	for index: int in roundi(lunge.travel_seconds / step):
		summed += MonsterMotor.lunge_velocity(lunge, (index + 0.5) * step) * step
	assert_almost_eq(summed, 1.8, 0.001, "the speed and the distance agree")


func test_lunge_push_off_stays_under_45_m_s2() -> void:
	var lunge: MonsterAttack = _archetype.attacks[MonsterFixtures.LUNGE]
	var step: float = 0.001
	var hardest: float = 0.0
	for index: int in roundi(lunge.travel_seconds / step):
		var t: float = index * step
		var change: float = (
			MonsterMotor.lunge_velocity(lunge, t + step) - MonsterMotor.lunge_velocity(lunge, t)
		)
		hardest = maxf(hardest, absf(change) / step)
	assert_lt(hardest, 45.0, "%.1f m/s²: about 4.5 g, a big dog's push-off" % hardest)
	assert_gt(hardest, 43.0, "the sine's own π²·d / 2T² is 43.9")


func test_lunge_starts_and_ends_at_rest() -> void:
	for attack: MonsterAttack in _archetype.attacks:
		assert_eq(MonsterMotor.lunge_velocity(attack, 0.0), 0.0)
		assert_eq(MonsterMotor.lunge_velocity(attack, attack.travel_seconds), 0.0)
		assert_eq(MonsterMotor.lunge_velocity(attack, -0.1), 0.0)
		assert_eq(MonsterMotor.lunge_velocity(attack, attack.travel_seconds + 0.1), 0.0)
		assert_eq(MonsterMotor.lunge_distance(attack, -0.1), 0.0)


func test_rake_is_a_short_quick_swipe() -> void:
	var rake: MonsterAttack = _archetype.attacks[MonsterFixtures.RAKE]
	assert_almost_eq(MonsterMotor.lunge_velocity(rake, 0.125), PI * 0.5 / (2.0 * 0.25), TOLERANCE)
	assert_almost_eq(MonsterMotor.lunge_distance(rake, 0.25), 0.5, TOLERANCE)


func test_lunge_lands_on_the_same_ground_at_30_60_and_144_hz() -> void:
	var lunge: MonsterAttack = _archetype.attacks[MonsterFixtures.LUNGE]
	for rate: int in RATES:
		var delta: float = 1.0 / rate
		var covered: float = 0.0
		var t: float = 0.0
		var marks: Dictionary = {}
		for tick: int in roundi(0.5 / delta):
			covered += MonsterMotor.lunge_step_speed(lunge, t, delta) * delta
			t = (tick + 1) * delta
			for mark: float in [1.0 / 6.0, 1.0 / 3.0]:
				if is_equal_approx(t, mark):
					marks[mark] = covered
		assert_almost_eq(covered, 1.8, TOLERANCE, "%d Hz: the whole lunge" % rate)
		for mark: float in [1.0 / 6.0, 1.0 / 3.0]:
			var expected: float = MonsterMotor.lunge_distance(lunge, mark)
			var why: String = "%d Hz at %.3f s" % [rate, mark]
			assert_almost_eq(marks.get(mark, -1.0) as float, expected, TOLERANCE, why)


func test_a_profile_with_no_length_is_a_step() -> void:
	assert_eq(MonsterMotor.sine_speed(1.0, 0.0, 0.1), 0.0)
	assert_eq(MonsterMotor.sine_distance(1.0, 0.0, 0.1), 1.0)
	var instant: float = MonsterMotor.sine_step_speed(1.0, 1.0, 0.5, 0.0)
	assert_eq(instant, MonsterMotor.sine_speed(1.0, 1.0, 0.5), "no step: the speed at that moment")
