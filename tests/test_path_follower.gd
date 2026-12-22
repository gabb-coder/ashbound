extends GutTest
## PathFollower, pure, with made-up ways: it heads for the next corner across
## the ground, passes over corners within corner_advance and those it was
## carried past, slows near the end and never faster than it can brake to a
## stop there, wants nothing once arrived or with no way, and asks for a new
## way when the goal moves far enough or its repath interval comes round,
## spread by its phase.

const EXACT: float = 0.0001
const SPEED: float = 6.5
const START: Vector3 = Vector3(100.0, 0.0, -50.0)
## Two packmates' repath phases, clear of whole ticks.
const FIRST_PHASE: float = 0.1
const SECOND_PHASE: float = 0.6

var archetype: MonsterArchetype
## Every way asked for: [from, to].
var asked: Array[Array] = []
## The way the made-up ground gives, corners relative to the start.
var way: PackedVector3Array = PackedVector3Array()


func before_each() -> void:
	archetype = MonsterFixtures.ashmaw()
	asked = []
	way = PackedVector3Array()


func _find(from: Vector3, to: Vector3) -> PackedVector3Array:
	asked.append([from, to])
	var corners: PackedVector3Array = PackedVector3Array()
	for corner: Vector3 in way:
		corners.append(START + corner)
	return corners


func _follower(phase: float = 0.0) -> PathFollower:
	return PathFollower.new(archetype, _find, phase)


func test_it_heads_across_the_ground_for_the_next_corner_past_the_near_ones() -> void:
	way = PackedVector3Array([
		Vector3.ZERO, Vector3(0.5, 0.0, 0.0), Vector3(0.5, 0.0, -10.0), Vector3(0.5, 2.0, -20.0)
	])
	var follower: PathFollower = _follower()
	follower.aim(START + way[3], START, 0.0)
	var wish: Vector3 = follower.velocity(START, SPEED)
	var toward: Vector3 = (way[2] - Vector3.ZERO).normalized()
	assert_almost_eq(wish.normalized().dot(toward), 1.0, EXACT, "the first corner beyond 0.6 m")
	assert_almost_eq(wish.length(), SPEED, EXACT, "at full speed far from the end")
	assert_eq(wish.y, 0.0, "across the ground")


func test_a_corner_it_was_carried_past_is_passed_over_not_turned_back_for() -> void:
	way = PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.0, -10.0), Vector3(10.0, 0.0, -10.0)])
	var follower: PathFollower = _follower()
	follower.aim(START + way[2], START, 0.0)
	follower.velocity(START, SPEED)
	var short: Vector3 = START + Vector3(1.0, 0.0, -8.0)
	var toward_corner: Vector3 = (START + way[1] - short).normalized()
	var wish: Vector3 = follower.velocity(short, SPEED)
	assert_almost_eq(wish.normalized().dot(toward_corner), 1.0, EXACT, "short of it: the corner")
	# Too fast to turn tight: 1.4 m wide of the corner and past it.
	var past: Vector3 = START + Vector3(1.0, 0.0, -11.0)
	wish = follower.velocity(past, SPEED)
	assert_almost_eq(wish.normalized().dot((START + way[2] - past).normalized()), 1.0, EXACT)


func test_it_slows_near_the_end_and_stops_wanting_once_arrived() -> void:
	way = PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.0, -5.0)])
	var follower: PathFollower = _follower()
	var goal: Vector3 = START + way[1]
	follower.aim(goal, START, 0.0)
	follower.velocity(START, SPEED)
	var near_end: float = archetype.slow_down_distance - 0.1
	var at: Vector3 = goal + Vector3(0.0, 0.0, near_end)
	var left: float = near_end
	var braking_speed: float = sqrt(2.0 * archetype.braking * (left - archetype.arrive_distance))
	var slowed: float = 1.0 * left / archetype.slow_down_distance
	assert_almost_eq(follower.velocity(at, 1.0).length(), slowed, EXACT, "slowed in")
	assert_almost_eq(follower.velocity(at, SPEED).length(), braking_speed, EXACT, "can stop")
	assert_false(follower.arrived(at))
	var there: Vector3 = goal + Vector3(0.0, 0.0, archetype.arrive_distance - 0.01)
	assert_eq(follower.velocity(there, SPEED), Vector3.ZERO, "arrived: no wish")
	assert_true(follower.arrived(there))


func test_with_no_way_it_wants_nothing_and_has_not_arrived() -> void:
	var follower: PathFollower = _follower()
	follower.aim(START + Vector3(0.0, 0.0, -5.0), START, 0.0)
	assert_false(follower.has_way())
	assert_eq(follower.velocity(START, SPEED), Vector3.ZERO)
	assert_false(follower.arrived(START))


func test_a_new_way_when_the_goal_moves_far_or_the_interval_comes_round() -> void:
	way = PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.0, -20.0)])
	var follower: PathFollower = _follower()
	var goal: Vector3 = START + way[1]
	var interval: float = archetype.repath_interval
	follower.aim(goal, START, 0.0)
	assert_eq(asked.size(), 1, "the first way")
	follower.aim(goal + Vector3(archetype.repath_goal_move - 0.1, 0.0, 0.0), START, interval * 0.5)
	assert_eq(asked.size(), 1, "a goal that moved a little keeps the way")
	follower.aim(goal + Vector3(archetype.repath_goal_move + 0.1, 0.0, 0.0), START, interval * 0.6)
	assert_eq(asked.size(), 2, "one that moved far gets a new one at once")
	follower.aim(goal + Vector3(archetype.repath_goal_move + 0.1, 0.0, 0.0), START, interval * 1.1)
	assert_eq(asked.size(), 3, "and the next interval brings one")
	follower.aim(Vector3.INF, START, interval * 1.2)
	assert_false(follower.has_way(), "no goal, no way")


func test_packmates_with_other_phases_ask_on_other_ticks() -> void:
	way = PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.0, -20.0)])
	var goal: Vector3 = START + way[1]
	var tick: float = 1.0 / Engine.physics_ticks_per_second
	var ticks: int = roundi(archetype.repath_interval / tick)
	var asked_on: Array[Array] = [[], []]
	var followers: Array[PathFollower] = [_follower(FIRST_PHASE), _follower(SECOND_PHASE)]
	for index: int in followers.size():
		for step: int in ticks * 3:
			var before: int = asked.size()
			followers[index].aim(goal, START, step * tick)
			if asked.size() > before:
				asked_on[index].append(step)
	for index: int in followers.size():
		var steps: Array = asked_on[index]
		assert_eq(steps.size(), 4, "the first way, then one every interval: %s" % [steps])
		for later: int in range(2, steps.size()):
			assert_eq(steps[later] - steps[later - 1], ticks, "an interval apart")
	for step: int in asked_on[1].slice(1):
		assert_false(asked_on[0].has(step), "never on the same tick: %s" % [asked_on])
