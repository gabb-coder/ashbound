extends GutTest
## How a monster's stride, breath and face are worked out: which paws are
## down and when, that both the stride and the breath follow what the body
## does and not a clock, and what its face shows in each state. Pure models.

const SETTINGS: MonsterFigureSettings = preload("res://src/enemies/archetypes/ashmaw_figure.tres")
const WALK_SPEED: float = 1.4
const TROT_SPEED: float = 3.5
const RUN_SPEED: float = 6.5
const TICK: float = 1.0 / 60.0

var _gait: MonsterGait


func before_each() -> void:
	_gait = MonsterGait.new(SETTINGS)


## Moves at `speed` for `seconds`, and returns how many paws were down at
## each step.
func _go(speed: float, seconds: float, delta: float = TICK) -> Array[int]:
	var down: Array[int] = []
	for step: int in roundi(seconds / delta):
		_gait.advance(speed * delta, speed, delta)
		var count: int = 0
		for leg: int in MonsterGait.LEGS:
			count += int(_gait.is_down(leg))
		down.append(count)
	return down


func test_a_walk_never_leaves_the_ground_and_a_gallop_does() -> void:
	_go(WALK_SPEED, 2.0)
	assert_gte(_go(WALK_SPEED, 2.0).min(), 2, "walking, at least two paws hold it up")
	_go(RUN_SPEED, 2.0)
	assert_eq(_go(RUN_SPEED, 2.0).min(), 0, "galloping, there is a moment in the air")


func test_a_trot_lands_diagonal_paws_together() -> void:
	_go(TROT_SPEED, 3.0)
	assert_almost_eq(_gait.level, 1.0, 0.01, "it trots")
	var difference: float = absf(angle_difference(
		_gait.leg_phase(MonsterGait.Leg.HIND_LEFT) * TAU,
		_gait.leg_phase(MonsterGait.Leg.FORE_RIGHT) * TAU
	))
	assert_lt(difference, 0.1, "left hind with right fore")


func test_a_body_that_stops_stops_stepping() -> void:
	_go(TROT_SPEED, 1.0)
	var phase: float = _gait.phase
	_go(0.0, 2.0)
	assert_eq(_gait.phase, phase, "the stride only moves with the ground")


func test_the_stride_is_the_same_at_any_frame_rate() -> void:
	_go(RUN_SPEED, 3.0)
	var strides: float = _gait.strides + _gait.phase
	_gait = MonsterGait.new(SETTINGS)
	_go(RUN_SPEED, 3.0, 1.0 / 144.0)
	assert_almost_eq(_gait.strides + _gait.phase, strides, 0.05)


func test_paws_keep_within_a_real_runners_rate() -> void:
	_go(RUN_SPEED, 2.0)
	var before: int = _gait.strides
	_go(RUN_SPEED, 10.0)
	var rate: float = (_gait.strides - before) / 10.0
	assert_between(rate, 1.5, 4.0, "strides a second at a full gallop")


func test_running_quickens_the_breath_and_rest_slows_it() -> void:
	var breath: MonsterBreath = MonsterBreath.new(SETTINGS)
	var rested: int = _breaths(breath, 0.0, 10.0)
	_breaths(breath, 1.0, 20.0)
	assert_gt(breath.exertion, 0.8, "winded by a long run")
	var blown: int = _breaths(breath, 0.2, 5.0) * 2
	assert_gt(blown, rested, "and breathing faster for it")
	_breaths(breath, 0.0, 120.0)
	assert_lt(breath.exertion, 0.1, "it gets its breath back")


func test_it_breathes_out_once_a_stride_at_a_gallop() -> void:
	var breath: MonsterBreath = MonsterBreath.new(SETTINGS)
	var out: int = 0
	for step: int in 400:
		out += int(breath.advance(TICK, 1.0, 0.05, 1.0))
	assert_eq(out, 20, "400 steps of a twentieth of a stride")


func _breaths(breath: MonsterBreath, effort: float, seconds: float) -> int:
	var out: int = 0
	for step: int in roundi(seconds / TICK):
		out += int(breath.advance(TICK, effort, 0.0, 0.0))
	return out


func _face(state: int, t: float, aux: int = 0) -> MonsterExpression:
	var face: MonsterExpression = MonsterExpression.new()
	face.update(MonsterFixtures.ashmaw(), SETTINGS, state, t, aux, Vector3.ZERO, 0.5)
	return face


func test_the_jaws_open_in_a_strike_and_meet_at_the_contact() -> void:
	for index: int in [MonsterFixtures.LUNGE, MonsterFixtures.RAKE]:
		var attack: MonsterAttack = MonsterFixtures.ashmaw().attacks[index]
		var widest: float = 0.0
		for step: int in 20:
			var t: float = attack.contact_at * step / 20.0
			widest = maxf(widest, _face(MonsterStateId.Id.STRIKE, t, index).jaw)
		assert_gt(widest, SETTINGS.strike_jaw * 0.8, "wide open on the way")
		var shut: float = _face(MonsterStateId.Id.STRIKE, attack.contact_at, index).jaw
		assert_almost_eq(shut, 0.0, 0.01, "shut at the contact")


func test_only_the_rake_raises_a_paw_and_only_the_lunge_leaps() -> void:
	var lunge: MonsterAttack = MonsterFixtures.lunge()
	var rake: MonsterAttack = MonsterFixtures.rake()
	var windup: int = MonsterStateId.Id.WINDUP
	var strike: int = MonsterStateId.Id.STRIKE
	assert_eq(_face(windup, lunge.commit_at, MonsterFixtures.LUNGE).rake_lift, 0.0)
	assert_eq(_face(windup, rake.commit_at, MonsterFixtures.RAKE).rake_lift, 1.0)
	assert_gt(_face(strike, lunge.contact_at, MonsterFixtures.LUNGE).leap, 0.5)
	assert_eq(_face(strike, rake.contact_at, MonsterFixtures.RAKE).leap, 0.0)


func test_it_holds_its_breath_from_the_windup_to_the_end_of_the_strike() -> void:
	assert_true(_face(MonsterStateId.Id.WINDUP, 0.1).holds_breath)
	assert_true(_face(MonsterStateId.Id.STRIKE, 0.1).holds_breath)
	assert_false(_face(MonsterStateId.Id.RECOVER, 0.1).holds_breath)
	assert_true(_face(MonsterStateId.Id.DEAD, 0.1).holds_breath, "and for good once dead")


func test_a_dead_body_goes_down_within_its_collapse() -> void:
	var archetype: MonsterArchetype = MonsterFixtures.ashmaw()
	assert_eq(_face(MonsterStateId.Id.DEAD, 0.0).fall, 0.0)
	assert_eq(_face(MonsterStateId.Id.DEAD, archetype.collapse_seconds).fall, 1.0)
