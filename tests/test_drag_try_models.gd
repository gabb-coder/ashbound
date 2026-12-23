extends GutTest
## The drag try-out's pure parts: standing still, the way back, the pull and
## the body that comes along behind it.

const TICK: float = 1.0 / 60.0
## From where you start to the lamp, m.
const DISTANCE: float = 30.0

var settings: HaulSettings


func before_each() -> void:
	settings = HaulSettings.new()


func _stand(stillness: Stillness, seconds: float, speed: float = 0.0, aim: float = 0.0) -> void:
	for _tick: int in roundi(seconds / TICK):
		stillness.step(speed, aim, true, TICK)


func test_three_seconds_of_standing_still_lets_it_come() -> void:
	var stillness: Stillness = Stillness.new(settings)
	_stand(stillness, 2.9)
	assert_false(stillness.is_willing())
	_stand(stillness, 0.2)
	assert_true(stillness.is_willing())


func test_walking_or_aiming_starts_the_wait_again_without_scaring_it() -> void:
	for how: Vector2 in [Vector2(4.0, 0.0), Vector2(0.0, 1.0)]:
		var stillness: Stillness = Stillness.new(settings)
		_stand(stillness, 4.0)
		stillness.step(how.x, how.y, true, TICK)
		assert_false(stillness.is_willing(), str(how))
		assert_false(stillness.is_still(), str(how))
		assert_false(stillness.scares(), str(how))


func test_hopping_on_the_spot_is_not_standing_still() -> void:
	var stillness: Stillness = Stillness.new(settings)
	_stand(stillness, 4.0)
	stillness.step(0.0, 0.0, false, TICK)
	assert_false(stillness.is_still())
	assert_false(stillness.scares())


func test_the_view_comes_round_no_faster_than_a_head_can_bear() -> void:
	for motion: float in [0.0, 1.0]:
		var most: float = lerpf(settings.view_turn_speed_calm, settings.view_turn_speed, motion)
		var left: float = PI
		var fastest: float = 0.0
		var seconds: float = 0.0
		while left > 0.02 and seconds < 5.0:
			var turn: float = settings.view_turn(left, motion, TICK)
			fastest = maxf(fastest, rad_to_deg(turn) / TICK)
			left -= turn
			seconds += TICK
		assert_almost_eq(fastest, most, 0.5, "all of it, and no more")
		assert_lt(seconds, 180.0 / most + 0.4, "and it gets there")
	assert_lt(settings.view_turn_speed, 301.0)


func test_running_or_shooting_scares_it() -> void:
	var stillness: Stillness = Stillness.new(settings)
	stillness.step(settings.running_speed, 0.0, true, TICK)
	assert_true(stillness.scares(), "running")
	_stand(stillness, 4.0)
	stillness.hear_shot()
	stillness.step(0.0, 0.0, true, TICK)
	assert_true(stillness.scares(), "a shot")
	assert_false(stillness.is_willing(), "a shot")
	stillness.step(0.0, 0.0, true, TICK)
	assert_false(stillness.scares(), "a shot scares once")


func test_walking_is_not_running() -> void:
	var movement: PlayerMovementSettings = load("res://src/player/default_movement_settings.tres")
	assert_lt(movement.walk_speed, settings.running_speed)
	assert_gt(movement.sprint_speed, settings.running_speed)


func test_the_way_back_goes_round_hot_ground_on_either_side() -> void:
	var from: Vector3 = Vector3(0.0, 0.0, 30.0)
	for x: float in [-1.5, -0.2, 0.2, 1.5]:
		var hot: Vector3 = Vector3(x, 0.0, 13.0)
		var route: HaulRoute = HaulRoute.new(from, Vector3.FORWARD, Vector3.ZERO, hot, 3.0)
		var nearest: float = INF
		var distance: float = 0.0
		while distance < route.length():
			nearest = minf(nearest, route.point_at(distance).distance_to(hot))
			distance += 0.1
		assert_gt(nearest, 2.7, "hot ground at %.1f" % x)
		assert_almost_eq(route.point_at(0.0), from, Vector3.ONE * 0.01)
		assert_almost_eq(route.point_at(route.length()), Vector3.ZERO, Vector3.ONE * 0.01)
		# The animal is on the side of the heat, between it and you.
		var side: float = HaulRoute.side_of(from, Vector3.ZERO, hot)
		assert_eq(side, signf(x), "seen going toward -Z, right is +X")


func test_the_way_back_has_no_corners() -> void:
	var route: HaulRoute = HaulRoute.new(
		Vector3(0.0, 0.0, 30.0), Vector3(0.6, 0.0, -0.8), Vector3.ZERO, Vector3(0.5, 0.0, 13.0), 3.0
	)
	var before: Vector3 = route.direction_at(0.0)
	var distance: float = 0.0
	while distance < route.length():
		var now: Vector3 = route.direction_at(distance)
		assert_lt(rad_to_deg(before.angle_to(now)), 6.0, "at %.1f m" % distance)
		before = now
		distance += 0.1


func test_a_way_of_no_length_still_has_a_direction() -> void:
	var route: HaulRoute = HaulRoute.new(
		Vector3.ONE, Vector3.ZERO, Vector3.ONE, Vector3.INF, 3.0
	)
	assert_true(route.direction_at(0.0).is_normalized())


func test_it_heaves_runs_looks_and_sets_you_down_at_the_end() -> void:
	var pull: HaulPull = HaulPull.new(settings, DISTANCE)
	var beats: Array[HaulPull.Beat] = [pull.beat]
	var fastest: float = 0.0
	var seconds: float = 0.0
	var moved_while_looking: float = 0.0
	while pull.beat != HaulPull.Beat.DONE and seconds < 60.0:
		var before: float = pull.covered
		var speed_before: float = pull.speed
		if pull.step(TICK, sin(seconds * 12.0)):
			beats.append(pull.beat)
		elif pull.beat == HaulPull.Beat.LOOK:
			moved_while_looking += pull.covered - before
		if pull.beat != HaulPull.Beat.DONE:
			assert_lt(
				absf(pull.speed - speed_before), 12.0 * TICK, "speed is never set, at %.2f s" % seconds
			)
		fastest = maxf(fastest, pull.speed)
		seconds += TICK
	assert_eq(beats, [
		HaulPull.Beat.THROWN, HaulPull.Beat.HEAVE, HaulPull.Beat.REST, HaulPull.Beat.HEAVE,
		HaulPull.Beat.RUN, HaulPull.Beat.HALT, HaulPull.Beat.LOOK, HaulPull.Beat.HEAVE,
		HaulPull.Beat.RUN, HaulPull.Beat.ARRIVE, HaulPull.Beat.DONE,
	] as Array[HaulPull.Beat])
	assert_almost_eq(pull.covered, DISTANCE, 0.02)
	assert_almost_eq(fastest, settings.run_speed, 0.05)
	assert_almost_eq(moved_while_looking, 0.0, 0.001)
	assert_between(seconds, 12.0, 20.0)


func test_a_short_way_is_hauled_to_its_end_too() -> void:
	for distance: float in [0.5, 2.0, 5.0, 17.0]:
		var pull: HaulPull = HaulPull.new(settings, distance)
		var seconds: float = 0.0
		while pull.beat != HaulPull.Beat.DONE and seconds < 60.0:
			pull.step(TICK, 0.0)
			seconds += TICK
		assert_eq(pull.beat, HaulPull.Beat.DONE, "%.1f m" % distance)
		assert_almost_eq(pull.covered, distance, 0.02)


func _body() -> DraggedBody:
	return DraggedBody.new(Vector3.ZERO, 0.0, 1.42, 1.42, 0.5)


func test_feet_stay_where_they_are_until_the_body_is_taut() -> void:
	var body: DraggedBody = _body()
	body.pull(Vector3(0.0, 0.0, 0.5), 0.42)
	assert_almost_eq(body.feet, Vector3.ZERO, Vector3.ONE * 0.001)
	body.pull(Vector3(0.0, 0.0, 4.0), 0.42)
	assert_almost_eq(body.shoulders.distance_to(body.feet), 1.42, 0.001)
	assert_almost_eq(body.feet.y, 0.0, 0.001)


func test_the_body_swings_round_behind_what_pulls_it() -> void:
	var body: DraggedBody = _body()
	# It was looking along -Z; hauled off toward +X, it ends facing -X.
	for step: int in 200:
		body.pull(Vector3(step * 0.05, 0.0, 0.0), 0.42)
	assert_almost_eq(body.along(), Vector3.LEFT, Vector3.ONE * 0.02)


func test_falling_does_not_spin_the_view() -> void:
	var body: DraggedBody = _body()
	var before: float = body.facing
	# Backwards and a little aside, as a spring past the shoulder pulls.
	for tick: int in 30:
		var share: float = tick / 29.0
		body.pull(Vector3(0.05, 0.0, 0.9) * share, lerpf(1.42, 0.42, share * share))
		assert_lt(absf(angle_difference(before, body.facing)), 0.15, "tick %d" % tick)
		before = body.facing


func test_hips_never_go_into_the_ground() -> void:
	var body: DraggedBody = _body()
	for height: float in [1.42, 1.0, 0.56, 0.42, 0.27]:
		body.pull(Vector3(0.0, 0.0, 3.0), height)
		var hips: Vector3 = body.hips(0.13)
		assert_gte(hips.y, 0.1299, "shoulders at %.2f" % height)
		assert_almost_eq(hips.distance_to(body.shoulders), 0.5, 0.01, "shoulders at %.2f" % height)


func test_a_nudge_while_upright_does_not_turn_you() -> void:
	var body: DraggedBody = _body()
	# The feet end up beside the shoulders, not in front of them.
	body.pull(Vector3(0.1, 0.0, 0.0), 1.36)
	assert_lt(absf(body.facing), 0.15)
