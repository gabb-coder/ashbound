extends GutTest
## Physics tick stamps on the session clock: they follow the clock, keep a
## tick apart while the clock repeats in a burst, start again from the clock
## after it is set, and never go backwards.

const TPS: int = 60
const TICK: float = 1.0 / TPS
const REANCHOR: float = 0.02
## The session clock reads whole milliseconds.
const MILLISECOND: float = 0.001
const EPSILON: float = 0.000001
const START: float = 5.0
const STEADY_TICKS: int = 600
const LONG_BURST: int = 8

var _clock: TickClock


func before_each() -> void:
	_clock = TickClock.new(TPS, REANCHOR)


## The session clock's reading at `seconds`, rounded to its millisecond.
func _reading(seconds: float) -> float:
	return roundf(seconds / MILLISECOND) * MILLISECOND


## Advances through `ticks` steady ticks from tick `first` and returns the
## stamps.
func _run_steady(first: int, ticks: int) -> Array[float]:
	var stamps: Array[float] = []
	for tick: int in range(first, first + ticks):
		stamps.append(_clock.advance(_reading(START + tick * TICK)))
	return stamps


func test_the_first_stamp_is_the_clock_reading() -> void:
	assert_eq(_clock.current(), 0.0, "nothing stamped yet")
	assert_almost_eq(_clock.advance(12.345), 12.345, EPSILON)
	assert_almost_eq(_clock.current(), 12.345, EPSILON)


func test_stamps_strictly_increase_a_tick_apart_on_a_steady_clock() -> void:
	var stamps: Array[float] = _run_steady(0, STEADY_TICKS)
	var worst_spacing_error: float = 0.0
	var worst_drift: float = 0.0
	for index: int in range(1, stamps.size()):
		worst_spacing_error = maxf(worst_spacing_error, absf(stamps[index] - stamps[index - 1] - TICK))
		worst_drift = maxf(worst_drift, absf(stamps[index] - _reading(START + index * TICK)))
	assert_lt(worst_spacing_error, EPSILON, "a tick apart; millisecond rounding never re-anchors")
	assert_lt(worst_drift, REANCHOR, "never further from the clock than the re-anchor limit")


func test_a_repeated_reading_in_a_burst_keeps_the_tick_spacing() -> void:
	var stamps: Array[float] = _run_steady(0, 10)
	var reading: float = _reading(START + 11 * TICK)
	stamps.append(_clock.advance(reading))
	stamps.append(_clock.advance(reading))
	stamps.append_array(_run_steady(12, 3))
	for index: int in range(1, stamps.size()):
		assert_almost_eq(stamps[index] - stamps[index - 1], TICK, EPSILON, "tick %d" % index)


func test_a_long_burst_still_increases_and_stays_near_the_clock() -> void:
	_run_steady(0, 20)
	var reading: float = _reading(START + 27 * TICK)
	var last: float = _clock.current()
	for tick: int in LONG_BURST:
		var stamp: float = _clock.advance(reading)
		assert_gte(stamp - last, TickClock.MIN_STEP_TICKS * TICK - EPSILON, "burst tick %d" % tick)
		assert_lt(stamp - reading, REANCHOR + LONG_BURST * TickClock.MIN_STEP_TICKS * TICK)
		last = stamp
	var after: Array[float] = _run_steady(28, 3)
	assert_gt(after[0], last)
	assert_lte(absf(after[2] - _reading(START + 30 * TICK)), REANCHOR, "back near the clock")


func test_a_clock_step_forward_re_anchors_on_the_clock() -> void:
	_run_steady(0, 20)
	var stepped: float = _reading(START + 20 * TICK + 0.05)
	assert_almost_eq(_clock.advance(stepped), stepped, EPSILON, "starts again from the clock")
	assert_almost_eq(_clock.advance(_reading(stepped + TICK)), stepped + TICK, EPSILON)


func test_a_clock_step_back_never_takes_the_stamps_backwards() -> void:
	var before: Array[float] = _run_steady(0, 20)
	var last: float = before[-1]
	var back: float = START + 20 * TICK - 0.5
	var caught_up_at: int = -1
	for tick: int in 120:
		var reading: float = _reading(back + tick * TICK)
		var stamp: float = _clock.advance(reading)
		assert_gte(stamp - last, TickClock.MIN_STEP_TICKS * TICK - EPSILON, "tick %d" % tick)
		last = stamp
		if caught_up_at < 0 and absf(stamp - reading) <= REANCHOR:
			caught_up_at = tick
	assert_between(caught_up_at, 1, 60, "the clock catches the stamps up within a second")


func test_reset_starts_again_from_the_clock_even_if_earlier() -> void:
	_run_steady(0, 20)
	_clock.reset()
	assert_eq(_clock.current(), 0.0)
	assert_almost_eq(_clock.advance(1.0), 1.0, EPSILON)
