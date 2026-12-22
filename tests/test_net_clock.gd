extends GutTest
## The shared session clock. A pretend host runs `HOST_AHEAD` seconds ahead
## of this peer, and answers arrive over a link with a known delay each way.

const HOST_AHEAD: float = 1234.5
const TOLERANCE: float = 0.0001

var _clock: NetClock


func before_each() -> void:
	_clock = NetClock.new()


## One question asked at `asked_at` that takes `out` seconds to reach the
## host and `back` seconds to return.
func _ask(asked_at: float, out: float, back: float) -> void:
	_clock.add_answer(asked_at, asked_at + out + HOST_AHEAD, asked_at + out + back)


func test_before_any_answer_the_two_clocks_are_taken_to_be_the_same() -> void:
	assert_false(_clock.is_synced())
	assert_eq(_clock.to_session(10.0), 10.0)
	assert_eq(_clock.to_local(10.0), 10.0)


func test_an_even_round_trip_gives_the_hosts_clock_exactly() -> void:
	_ask(5.0, 0.04, 0.04)
	assert_true(_clock.is_synced())
	assert_almost_eq(_clock.to_session(7.0), 7.0 + HOST_AHEAD, TOLERANCE)
	assert_almost_eq(_clock.to_local(7.0 + HOST_AHEAD), 7.0, TOLERANCE)
	assert_almost_eq(_clock.get_round_trip(), 0.08, TOLERANCE)


func test_an_uneven_round_trip_is_wrong_by_at_most_half_the_trip() -> void:
	_ask(5.0, 0.01, 0.09)
	var error: float = absf(_clock.to_session(7.0) - (7.0 + HOST_AHEAD))
	assert_almost_eq(error, 0.04, TOLERANCE)
	assert_lte(error, _clock.get_round_trip() * 0.5 + TOLERANCE)


func test_a_quicker_answer_replaces_a_slower_one() -> void:
	_ask(5.0, 0.01, 0.19)
	_ask(5.5, 0.02, 0.02)
	assert_almost_eq(_clock.to_session(7.0), 7.0 + HOST_AHEAD, TOLERANCE)


func test_a_slower_answer_does_not_disturb_a_good_estimate() -> void:
	_ask(5.0, 0.02, 0.02)
	_ask(5.5, 0.01, 0.3)
	_ask(6.0, 0.25, 0.01)
	assert_almost_eq(_clock.to_session(7.0), 7.0 + HOST_AHEAD, TOLERANCE)


## Its own clock stood still meanwhile, so the host's has got ahead.
func test_a_computer_that_slept_agrees_with_the_host_again_at_the_next_answer() -> void:
	_ask(5.0, 0.01, 0.01)
	_ask(50.0, 0.15, 0.10)
	assert_almost_eq(_clock.to_session(50.0), 50.0 + HOST_AHEAD, TOLERANCE, "only slower")
	var slept: float = 5.0
	_clock.add_answer(52.0, 52.0 + slept + HOST_AHEAD + 0.15, 52.25)
	assert_almost_eq(_clock.to_session(52.0), 52.0 + slept + HOST_AHEAD, 0.05)


func test_an_old_lucky_answer_gives_way_in_time() -> void:
	_clock.staleness_per_second = 0.001
	_ask(5.0, 0.01, 0.01)
	# The clocks have drifted apart by 30 ms an hour later; the best trips
	# now are 40 ms, slower than the old best but within what age allows.
	var later: float = 5.0 + 3600.0
	_clock.add_answer(later, later + 0.02 + HOST_AHEAD + 0.03, later + 0.04)
	assert_almost_eq(_clock.to_session(later), later + HOST_AHEAD + 0.03, TOLERANCE)


func test_nonsense_answers_are_ignored() -> void:
	_clock.add_answer(5.0, NAN, 5.1)
	_clock.add_answer(5.0, 100.0, 4.0)
	assert_false(_clock.is_synced())


func test_reset_forgets_the_host() -> void:
	_ask(5.0, 0.02, 0.02)
	_clock.reset()
	assert_false(_clock.is_synced())
	assert_eq(_clock.to_session(7.0), 7.0)


func test_this_peer_alone_is_its_own_host() -> void:
	assert_almost_eq(NetManager.session_time(), NetManager.local_time(), 0.01)
