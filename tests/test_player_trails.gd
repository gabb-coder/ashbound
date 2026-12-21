extends GutTest

const SETTINGS: LagCompensationSettings = preload("res://src/net/default_lag_compensation.tres")
## Player states arrive this often, Hz.
const STATES_PER_SECOND: float = 20.0
const ALICE: int = 2
const BOB: int = 3
const STAND_HEIGHT: float = 1.8
const CROUCH_HEIGHT: float = 1.2
const EPSILON: float = 0.00001

var _trails: PlayerTrails


func before_each() -> void:
	_trails = PlayerTrails.new(
		SETTINGS.trail_capacity(STATES_PER_SECOND), SETTINGS.trail_restart_seconds
	)


func _coverage(peer_id: int, time: float) -> PositionHistory.Coverage:
	return _trails.sample(peer_id, time)[PlayerTrails.COVERAGE]


func test_capacity_covers_the_trail_at_twenty_states_a_second() -> void:
	assert_eq(SETTINGS.trail_capacity(STATES_PER_SECOND), 62)


func test_each_players_states_must_come_in_order() -> void:
	assert_true(_trails.record(ALICE, 5.0, Vector3.ZERO, STAND_HEIGHT))
	assert_false(_trails.record(ALICE, 5.0, Vector3.ONE, STAND_HEIGHT), "the same sent_at")
	assert_false(_trails.record(ALICE, 4.9, Vector3.ONE, STAND_HEIGHT), "an older one")
	assert_true(_trails.record(BOB, 1.0, Vector3.ONE, STAND_HEIGHT), "another player's clock")
	assert_true(_trails.record(ALICE, 5.05, Vector3.ONE, STAND_HEIGHT))
	assert_eq(_trails.newest_time(ALICE), 5.05)
	assert_eq(_trails.newest_time(BOB), 1.0)


## States sent before a player's clock synced are stamped ahead of every
## synced one when that clock steps back on syncing. The first synced state
## starts the trail again rather than being refused until they are passed.
func test_a_state_stamped_far_before_the_newest_starts_the_trail_again() -> void:
	var restart: float = SETTINGS.trail_restart_seconds
	assert_true(_trails.record(ALICE, 14.0, Vector3.ZERO, STAND_HEIGHT), "before the clock synced")
	var out_of_order: float = 14.0 - restart * 0.5
	assert_false(_trails.record(ALICE, out_of_order, Vector3.ONE, STAND_HEIGHT), "out of order")
	assert_true(_trails.record(ALICE, 14.0 - restart * 2.0, Vector3.ONE, STAND_HEIGHT), "synced")
	assert_eq(_trails.newest_time(ALICE), 14.0 - restart * 2.0)
	var early_gone: bool = _coverage(ALICE, 14.0) == PositionHistory.Coverage.AFTER_NEWEST
	assert_true(early_gone, "the state from before the clock synced is gone")
	assert_eq(_trails.sample(ALICE, 14.0)[PlayerTrails.FEET], Vector3.ONE)


func test_a_time_inside_the_trail_is_interpolated() -> void:
	_trails.record(ALICE, 5.0, Vector3(0.0, 0.0, 0.0), STAND_HEIGHT)
	_trails.record(ALICE, 5.05, Vector3(1.0, 0.0, -2.0), CROUCH_HEIGHT)
	var sample: Dictionary = _trails.sample(ALICE, 5.025)
	assert_eq(sample[PlayerTrails.COVERAGE], PositionHistory.Coverage.INSIDE)
	assert_almost_eq(sample[PlayerTrails.FEET], Vector3(0.5, 0.0, -1.0), Vector3.ONE * EPSILON)
	assert_almost_eq(sample[PlayerTrails.HEIGHT], STAND_HEIGHT, EPSILON, "the taller of the two")


func test_times_outside_the_trail_are_clamped_and_reported() -> void:
	_trails.record(ALICE, 5.0, Vector3(-1.0, 0.0, 0.0), STAND_HEIGHT)
	_trails.record(ALICE, 5.05, Vector3(1.0, 0.0, 0.0), STAND_HEIGHT)
	assert_eq(_coverage(ALICE, 4.0), PositionHistory.Coverage.BEFORE_OLDEST)
	assert_eq(_trails.sample(ALICE, 4.0)[PlayerTrails.FEET], Vector3(-1.0, 0.0, 0.0))
	assert_eq(_coverage(ALICE, 5.2), PositionHistory.Coverage.AFTER_NEWEST)
	assert_eq(_trails.sample(ALICE, 5.2)[PlayerTrails.FEET], Vector3(1.0, 0.0, 0.0))


func test_a_player_with_no_trail_samples_empty() -> void:
	var sample: Dictionary = _trails.sample(BOB, 1.0)
	assert_eq(sample[PlayerTrails.COVERAGE], PositionHistory.Coverage.EMPTY)
	assert_eq(sample[PlayerTrails.FEET], Vector3.ZERO)
	assert_eq(sample[PlayerTrails.HEIGHT], 0.0)
	assert_true(is_nan(_trails.newest_time(BOB)))


func test_forgetting_a_player_drops_only_their_trail() -> void:
	_trails.record(ALICE, 5.0, Vector3.ZERO, STAND_HEIGHT)
	_trails.record(BOB, 5.0, Vector3.ONE, STAND_HEIGHT)
	_trails.forget(ALICE)
	assert_eq(_coverage(ALICE, 5.0), PositionHistory.Coverage.EMPTY)
	assert_eq(_coverage(BOB, 5.0), PositionHistory.Coverage.INSIDE)
	assert_true(_trails.record(ALICE, 1.0, Vector3.ZERO, STAND_HEIGHT), "a rejoin starts afresh")


func test_clear_drops_every_trail() -> void:
	_trails.record(ALICE, 5.0, Vector3.ZERO, STAND_HEIGHT)
	_trails.record(BOB, 5.0, Vector3.ONE, STAND_HEIGHT)
	_trails.clear()
	assert_eq(_coverage(ALICE, 5.0), PositionHistory.Coverage.EMPTY)
	assert_eq(_coverage(BOB, 5.0), PositionHistory.Coverage.EMPTY)
