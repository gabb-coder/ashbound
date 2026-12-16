extends GutTest
## Placing another peer's send times on this peer's clock.

const SEND_INTERVAL: float = 0.05
## The other peer's clock reads this much less than ours.
const CLOCK_DIFFERENCE: float = 1234.5
const TRIP: float = 0.08
const JITTER: float = 0.04
const UPDATES: int = 200
const TOLERANCE: float = 0.0001

var _clock: RemoteClock


func before_each() -> void:
	_clock = RemoteClock.new()


func test_the_first_update_belongs_to_the_moment_it_arrived() -> void:
	assert_almost_eq(_clock.to_local(10.0, 500.0), 500.0, TOLERANCE)


func test_uneven_arrivals_keep_the_spacing_they_were_sent_with() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var worst_spacing_error: float = 0.0
	var previous: float = 0.0
	for index: int in UPDATES:
		var sent: float = index * SEND_INTERVAL
		var arrived: float = sent + CLOCK_DIFFERENCE + TRIP + rng.randf() * JITTER
		var local: float = _clock.to_local(sent, arrived)
		assert_true(local <= arrived + TOLERANCE, "an update never belongs to the future")
		# The quickest trip shows up within the first few dozen updates.
		if index > UPDATES / 2:
			worst_spacing_error = maxf(worst_spacing_error, absf(local - previous - SEND_INTERVAL))
		previous = local
	# Each quicker trip seen nudges the estimate once; the jitter is 40 ms.
	assert_lt(worst_spacing_error, 0.005, "spacing is as sent, within 5 ms")


func test_a_slowly_drifting_clock_is_followed() -> void:
	# The sender's clock runs a little slow, so the gap keeps growing.
	var drift_per_second: float = _clock.drift_allowance / 2.0
	var local: float = 0.0
	var arrived: float = 0.0
	for index: int in UPDATES:
		var sent: float = index * SEND_INTERVAL
		arrived = sent + CLOCK_DIFFERENCE + TRIP + sent * drift_per_second
		local = _clock.to_local(sent, arrived)
	assert_almost_eq(local, arrived, 0.001, "the estimate did not fall behind")


func test_a_long_stall_measures_the_gap_afresh() -> void:
	_clock.to_local(0.0, 100.0)
	var stalled: float = 100.0 + SEND_INTERVAL + _clock.resync_after + 0.5
	assert_almost_eq(_clock.to_local(SEND_INTERVAL, stalled), stalled, TOLERANCE)


func test_a_late_update_stays_in_its_place() -> void:
	_clock.to_local(0.0, 100.0)
	var late: float = _clock.to_local(SEND_INTERVAL, 100.0 + SEND_INTERVAL + 0.03)
	assert_almost_eq(late, 100.0 + SEND_INTERVAL, 0.001, "30 ms late, still 50 ms after the first")
