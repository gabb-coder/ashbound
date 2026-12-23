extends GutTest
## Whether the host believes one report after another, on flat ground with no
## scene: MovementJudge and, for sending back, WatchedPlayer. What real
## players and cheats do over real ground is in test_honest_movement.gd and
## test_cheated_movement.gd.

const LIMITS: MovementLimits = preload("res://src/net/default_movement_limits.tres")
const MOVEMENT: PlayerMovementSettings = preload("res://src/player/default_movement_settings.tres")
const STAND: PlayerStance.Kind = PlayerStance.Kind.STAND
const DOWNED: PlayerStance.Kind = PlayerStance.Kind.DOWNED
const ACCEPTED: MovementJudge.Verdict = MovementJudge.Verdict.ACCEPTED
const STALE: MovementJudge.Verdict = MovementJudge.Verdict.STALE
const EVERY: float = 0.05
const START: float = 50.0

var _player: WatchedPlayer
var _ground: FlatGround
var _now: float


class FlatGround:
	extends MovementSurroundings
	var has_monster: bool = false
	var is_box_there: bool = false
	var is_cliff: bool = false
	var radius: float = INF

	func is_in_world(at: Vector3) -> bool:
		return at.length() < radius

	func ground_height(_at: Vector3) -> float:
		return 0.0

	func is_held_up(_at: Vector3, _reach: float) -> bool:
		return is_box_there

	func is_too_steep(_from: Vector3, _to: Vector3) -> bool:
		return is_cliff

	func is_near_monster(_at: Vector3) -> bool:
		return has_monster

	func is_carried(at: Vector3) -> bool:
		return has_monster and at.y <= LIMITS.monster_back


func before_each() -> void:
	_player = WatchedPlayer.new(LIMITS, MOVEMENT)
	_ground = FlatGround.new()
	_now = START


## A report that arrives the moment it is sent.
func _report(at: Vector3, stance: PlayerStance.Kind = STAND) -> MovementJudge.Verdict:
	_player.take(_now, at, stance, _now, _ground)
	return _player.verdict


## Reports for `seconds` from `from` at `velocity`; returns the last verdict.
func _go(
	from: Vector3, velocity: Vector3, seconds: float, stance: PlayerStance.Kind = STAND
) -> MovementJudge.Verdict:
	for step: int in roundi(seconds / EVERY):
		_now += EVERY
		_report(from + velocity * EVERY * (step + 1), stance)
	return _player.verdict


func test_the_limits_follow_from_how_players_move() -> void:
	assert_gt(LIMITS.run_speed(MOVEMENT), 7.0, "a run straight down the steepest ground")
	assert_lt(LIMITS.run_speed(MOVEMENT), MOVEMENT.sprint_speed * 1.5)
	assert_lt(LIMITS.crawl_speed(MOVEMENT), LIMITS.run_speed(MOVEMENT) * 0.2)
	assert_gt(LIMITS.climb_speed(MOVEMENT), MOVEMENT.vault_rise_speed)
	assert_gt(LIMITS.climb_slack, MOVEMENT.jump_height)


func test_a_player_nothing_was_expected_of_starts_where_it_says() -> void:
	assert_eq(_report(Vector3(2060.0, 0.0, -7.0)), ACCEPTED)
	assert_eq(_player.judge.place, Vector3(2060.0, 0.0, -7.0))


func test_a_refused_report_moves_nothing_and_what_is_earned_goes_on() -> void:
	_report(Vector3.ZERO)
	_now += EVERY
	assert_eq(_report(Vector3.RIGHT * 6.0), MovementJudge.Verdict.TOO_FAST)
	assert_true(_player.starts_refusals)
	assert_eq(_player.judge.place, Vector3.ZERO)
	_now += 0.7
	assert_eq(_report(Vector3.RIGHT * 6.0), ACCEPTED)
	assert_false(_player.must_go_back)


func test_each_thing_no_body_can_do_has_its_verdict() -> void:
	_ground.radius = 500.0
	_report(Vector3.ZERO)
	_now += EVERY
	assert_eq(_report(Vector3.RIGHT * 40.0), MovementJudge.Verdict.TELEPORT)
	assert_true(_player.must_go_back)
	assert_eq(_report(Vector3.UP * 5.0 + Vector3.RIGHT * 0.01), MovementJudge.Verdict.TOO_HIGH)
	assert_eq(_report(Vector3.DOWN), MovementJudge.Verdict.UNDERGROUND)
	assert_eq(_report(Vector3.RIGHT * 501.0), MovementJudge.Verdict.OUTSIDE_THE_WORLD)
	assert_eq(_go(Vector3.ZERO, Vector3.UP * 2.5, 3.0), MovementJudge.Verdict.HOVERING)


func test_old_repeated_and_future_reports_are_dropped_without_blame() -> void:
	_report(Vector3.ZERO)
	_now += 5.0
	for sent_at: float in [START, START - 1.0, _now - LIMITS.oldest_report - 0.1, _now + 1.0]:
		assert_false(_player.take(sent_at, Vector3.RIGHT * 90.0, STAND, _now, _ground))
		assert_eq(_player.verdict, STALE)
		assert_false(_player.starts_refusals)
	assert_eq(_report(Vector3.RIGHT * 2.0), ACCEPTED)


## Its clock is put back 0.3 s by a better answer from the host.
func test_a_step_of_the_players_clock_is_no_offence() -> void:
	var refused: int = 0
	for step: int in 100:
		_now += EVERY
		var stamp: float = _now + (0.3 if step < 40 else 0.0)
		_player.take(stamp, Vector3.RIGHT * 6.9 * EVERY * step, STAND, _now, _ground)
		refused += 1 if _player.starts_refusals else 0
	assert_eq(refused, 0)
	assert_eq(_player.verdict, ACCEPTED)


func test_a_flood_of_reports_is_cut_off() -> void:
	var taken: int = 0
	for step: int in 1000:
		_now += 0.001
		taken += 1 if _player.take(_now, Vector3.ZERO, STAND, _now, _ground) else 0
	assert_between(taken, 60, roundi(LIMITS.reports_per_second * 2.0) + 1)


func test_sent_back_only_after_patience_and_not_again_at_once() -> void:
	_go(Vector3.ZERO, Vector3.ZERO, 1.0)
	var times: Array[float] = []
	var cheating_since: float = _now
	for step: int in 60:
		_now += EVERY
		_report(Vector3.RIGHT * (6.0 + 20.0 * EVERY * step))
		if _player.must_go_back:
			times.append(_now - cheating_since)
	assert_gt(times.size(), 0)
	assert_between(times[0], EVERY, LIMITS.patience + 2.0 * EVERY)
	for index: int in range(1, times.size()):
		assert_gt(times[index] - times[index - 1], LIMITS.send_back_interval - EVERY)


func test_sent_back_to_the_ground_not_into_the_air() -> void:
	_go(Vector3.ZERO, Vector3.ZERO, 1.0)
	_go(Vector3.ZERO, Vector3.UP * 2.5, 3.0)
	assert_almost_eq(_player.judge.footing.place.y, 0.0, 0.01)


## A body may seem a little under the ground without being refused, but nobody
## is put down there.
func test_sent_back_onto_the_ground_not_into_it() -> void:
	_report(Vector3.DOWN * 0.3)
	assert_almost_eq(_player.judge.footing.place.y, 0.0, 0.001, "from the first report")
	_go(Vector3.ZERO, Vector3.DOWN * 0.5, 2.0)
	assert_eq(_player.verdict, MovementJudge.Verdict.UNDERGROUND)
	assert_lt(_player.judge.place.y, -0.4)
	assert_almost_eq(_player.judge.footing.place.y, 0.0, 0.001)


## The first report after a silence shows it 9 m up, still falling.
func test_a_fall_of_which_the_beginning_was_missed() -> void:
	_ground.is_box_there = true
	_go(Vector3.UP * 30.0, Vector3.ZERO, 1.0)
	_ground.is_box_there = false
	var fell_at: float = _now
	_now += 2.0
	while _player.judge.place.y > 0.0:
		_now += EVERY
		var height: float = maxf(30.0 - 0.5 * MOVEMENT.gravity * pow(_now - fell_at, 2.0), 0.0)
		assert_eq(_report(Vector3.UP * height), ACCEPTED, "%.1f m up" % height)


func test_what_was_sent_before_a_move_was_known_is_not_held_against_it() -> void:
	_go(Vector3.ZERO, Vector3.ZERO, 1.0)
	_player.judge.expect(Vector3.RIGHT * 300.0, _now)
	assert_eq(_go(Vector3.ZERO, Vector3.FORWARD, 2.0), STALE)
	assert_eq(_player.judge.place, Vector3.RIGHT * 300.0)
	_now += EVERY
	assert_eq(_report(Vector3.RIGHT * 301.0), ACCEPTED)
	_now += EVERY
	assert_eq(_report(Vector3.ZERO), MovementJudge.Verdict.TELEPORT, "it knows by now")


func test_a_player_that_never_goes_where_it_is_put_is_told_again() -> void:
	_go(Vector3.ZERO, Vector3.ZERO, 1.0)
	_player.judge.expect(Vector3.RIGHT * 300.0, _now)
	var verdict: MovementJudge.Verdict = _go(
		Vector3.ZERO, Vector3.ZERO, LIMITS.word_seconds + 1.0
	)
	assert_eq(verdict, MovementJudge.Verdict.TELEPORT)


## It died a step from where it respawns, so its place tells nothing.
func test_a_dead_player_is_not_up_before_it_says_so() -> void:
	_go(Vector3.ZERO, Vector3.ZERO, 1.0, DOWNED)
	_player.judge.expect(Vector3.RIGHT, _now, true)
	assert_eq(_go(Vector3.ZERO, Vector3.ZERO, 1.0, DOWNED), STALE)
	assert_eq(_player.judge.place, Vector3.RIGHT)
	_now += EVERY
	assert_eq(_report(Vector3.RIGHT), ACCEPTED)


func test_a_downed_player_may_crawl_but_not_run() -> void:
	_player.judge.set_down(true, _now)
	_go(Vector3.ZERO, Vector3.RIGHT * MOVEMENT.crawl_speed, 5.0, DOWNED)
	assert_eq(_player.verdict, ACCEPTED)
	var at: Vector3 = _player.judge.place
	assert_eq(_go(at, Vector3.RIGHT * 4.0, 1.5, DOWNED), MovementJudge.Verdict.TOO_FAST)


func test_up_and_down_again_while_nothing_got_through() -> void:
	_player.judge.set_down(true, _now)
	_go(Vector3.ZERO, Vector3.ZERO, 5.0, DOWNED)
	_player.judge.set_down(false, _now)
	_player.judge.set_down(true, _now + 1.2)
	_now += 1.5
	assert_eq(_report(Vector3.RIGHT * MOVEMENT.sprint_speed * 1.4, DOWNED), ACCEPTED)


## It respawned 9 m from where it died, and was downed before it heard of that.
func test_down_again_before_it_knew_it_was_up() -> void:
	_player.judge.set_down(true, _now)
	_go(Vector3.ZERO, Vector3.ZERO, 5.0, DOWNED)
	_player.judge.expect(Vector3.RIGHT * 9.0, _now, true)
	_player.judge.set_down(false, _now)
	_player.judge.set_down(true, _now + 0.5)
	assert_eq(_go(Vector3.ZERO, Vector3.ZERO, 2.0, DOWNED), STALE)
	for step: int in roundi((LIMITS.word_seconds + 1.0) / EVERY):
		_now += EVERY
		_report(Vector3.RIGHT * 10.0, DOWNED)
		assert_false(_player.starts_refusals)
	assert_eq(_player.judge.place, Vector3.RIGHT * 10.0)


func test_the_host_waits_for_its_word_to_reach_a_downed_player() -> void:
	_player.judge.set_down(true, _now)
	assert_eq(_go(Vector3.ZERO, Vector3.ZERO, LIMITS.word_seconds * 0.5), ACCEPTED)
	# Nothing gets through for a while, that word included.
	_now += 4.0
	assert_eq(_go(Vector3.ZERO, Vector3.ZERO, LIMITS.word_seconds * 0.5 - 0.5), ACCEPTED)
	assert_eq(_go(Vector3.ZERO, Vector3.ZERO, 1.0), MovementJudge.Verdict.NOT_DOWN)
	_player.judge.set_down(false, _now)
	assert_eq(_go(Vector3.ZERO, Vector3.ZERO, 1.0), ACCEPTED)


func test_a_monster_may_shove_a_player_along_and_hold_it_up() -> void:
	_ground.has_monster = true
	assert_eq(_go(Vector3.ZERO, Vector3.RIGHT * 12.0, 3.0), ACCEPTED)
	assert_eq(_go(_player.judge.place, Vector3.UP * 0.55, 2.0), ACCEPTED)
	assert_eq(_go(_player.judge.place, Vector3.ZERO, 3.0), ACCEPTED)
	_ground.has_monster = false
	assert_eq(_go(_player.judge.place, Vector3.ZERO, 3.0), MovementJudge.Verdict.HOVERING)


func test_a_player_that_floats_over_a_monster_is_not_on_it() -> void:
	_ground.has_monster = true
	assert_eq(_go(Vector3.ZERO, Vector3.UP * 2.5, 3.0), MovementJudge.Verdict.HOVERING)


## While its stamps stand still its arrivals earn, and the other way round.
func test_the_two_clocks_cannot_be_spent_in_turn() -> void:
	_report(Vector3.ZERO)
	var started: float = _now
	var stamp: float = _now + 0.45
	var x: float = 0.0
	for step: int in 20 * 20:
		_now += EVERY
		stamp += 0.0001
		var stride: float = LIMITS.run_speed(MOVEMENT) * EVERY * 0.99
		if step % 38 == 37:
			stamp = _now + 0.45
			stride += 14.0
		if _player.take(stamp, Vector3.RIGHT * (x + stride), STAND, _now, _ground):
			x += stride
		if _player.must_go_back:
			_player.judge.send_back(_now)
			x = _player.judge.place.x
	var spare: float = LIMITS.oldest_report + LIMITS.furthest_ahead
	var most: float = LIMITS.run_speed(MOVEMENT) * (_now - started + spare)
	assert_lte(x, most + LIMITS.distance_slack)


func test_height_lost_buys_no_more_than_a_fall_takes_time_for() -> void:
	_ground.is_box_there = true
	_report(Vector3.UP * 46.0)
	_now += EVERY
	assert_eq(_report(Vector3.RIGHT * 70.0), MovementJudge.Verdict.TELEPORT)
	_now += 0.5
	assert_eq(_report(Vector3(5.5, 40.0, 0.0)), ACCEPTED, "11 m/s down a wall")


## Seen twice a second, too seldom to tell whether it touches the ground.
func test_reporting_seldom_is_no_way_to_stay_up() -> void:
	for every: float in [0.5, 1.0, 2.0, 5.0]:
		_player = WatchedPlayer.new(LIMITS, MOVEMENT)
		_report(Vector3.ZERO)
		var up: float = LIMITS.support_reach + LIMITS.touchdown_speed * every - 0.1
		var in_air: float = 0.0
		while not _player.must_go_back and in_air < 60.0:
			_now += every
			in_air += every
			_report(Vector3.UP * minf(up, in_air * 2.9))
		assert_lte(in_air, 15.0, "seen every %.1f s" % every)
		assert_almost_eq(_player.judge.footing.place.y, 0.0, 0.01)


func test_a_player_that_hears_seldom_still_has_to_go_down() -> void:
	_report(Vector3.ZERO)
	_player.judge.set_down(true, _now)
	var put_down_at: float = _now
	while _player.verdict != MovementJudge.Verdict.NOT_DOWN and _now - put_down_at < 60.0:
		_now += LIMITS.oldest_report + EVERY
		_report(Vector3.ZERO)
	var most: float = LIMITS.word_seconds + LIMITS.word_silence_seconds
	assert_between(_now - put_down_at, LIMITS.word_seconds * 2.0, most + 2.0)


func test_a_long_silence_saves_up_no_more_than_a_few_seconds_of_running() -> void:
	_report(Vector3.ZERO)
	_now += 2.0
	assert_eq(_report(Vector3.RIGHT * 13.0), ACCEPTED)
	_now += 60.0
	assert_eq(_report(Vector3.RIGHT * 170.0), MovementJudge.Verdict.TELEPORT)
	assert_eq(_report(Vector3.RIGHT * 48.0), ACCEPTED)


func test_a_cliff_can_be_jumped_onto_but_not_climbed() -> void:
	_ground.is_box_there = true
	_ground.is_cliff = true
	_report(Vector3.ZERO)
	var highest: float = 0.0
	for step: int in 20 * 20:
		_now += EVERY
		if _report(Vector3.UP * (_player.judge.place.y + 0.1)) == ACCEPTED:
			highest = _player.judge.place.y
		if _player.must_go_back:
			_player.judge.send_back(_now)
	assert_between(highest, MOVEMENT.jump_height, LIMITS.climb_slack + 0.6)
	_ground.is_cliff = false
	assert_eq(_go(_player.judge.place, Vector3.UP * 2.5, 2.0), ACCEPTED)


## Small hops, each ending where it began, as on a face a body only just slides
## off.
func test_hopping_on_the_spot_on_a_steep_face_is_no_offence() -> void:
	_ground.is_box_there = true
	_ground.is_cliff = true
	_report(Vector3.ZERO)
	for step: int in 30 * 20:
		_now += EVERY
		assert_eq(_report(Vector3.UP * 0.8 * sin(PI * (step % 12) / 12.0)), ACCEPTED, str(step))
		if _player.verdict != ACCEPTED:
			return


## Rising and dropping back in any rhythm, with stamps that are off by turns.
func test_no_rhythm_of_hops_gets_a_player_up_a_steep_face() -> void:
	_ground.is_box_there = true
	_ground.is_cliff = true
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4
	for attempt: int in 40:
		_player = WatchedPlayer.new(LIMITS, MOVEMENT)
		_player.judge.expect(Vector3.ZERO, _now)
		_go(Vector3.ZERO, Vector3.ZERO, 3.0)
		var rise: float = rng.randf_range(0.05, 1.0)
		var drop: float = rng.randf_range(0.0, 3.0)
		var every: int = rng.randi_range(2, 12)
		var skew: float = rng.randf_range(-0.2, 0.2)
		var highest: float = 0.0
		for step: int in 20 * 20:
			_now += EVERY
			var up: float = -drop if step % every == 0 else rise
			var at: Vector3 = Vector3.UP * maxf(_player.judge.place.y + up, 0.0)
			if _player.take(_now + skew * (step % 2), at, STAND, _now, _ground):
				highest = maxf(highest, at.y)
		assert_lt(highest, LIMITS.climb_slack + 0.7, "%.2f up, %.2f down" % [rise, drop])


func test_something_to_stand_on_holds_a_player_up() -> void:
	_ground.is_box_there = true
	assert_eq(_go(Vector3.UP * 1.0, Vector3.UP * 1.0, 3.0), ACCEPTED)
	assert_eq(_go(_player.judge.place, Vector3.ZERO, 3.0), ACCEPTED)
