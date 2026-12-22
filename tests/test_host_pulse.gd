extends GutTest
## When a client takes its host for silent.

const STEP: float = 0.1

var _pulse: HostPulse


func before_each() -> void:
	_pulse = HostPulse.new()


## Seconds of quiet before a change is reported; -1 when none is in `limit`.
func _seconds_to_change(limit: float) -> float:
	for i: int in roundi(limit / STEP):
		if _pulse.tick(STEP):
			return (i + 1) * STEP
	return -1.0


func test_a_host_that_keeps_talking_is_not_silent() -> void:
	for _i: int in 200:
		assert_false(_pulse.tick(STEP))
		_pulse.heard()
	assert_false(_pulse.is_silent)


func test_a_quiet_host_is_silent_once() -> void:
	var limit: float = _pulse.silent_after_seconds
	assert_almost_eq(_seconds_to_change(2.0 * limit), limit, 1.5 * STEP)
	assert_true(_pulse.is_silent)
	assert_eq(_seconds_to_change(2.0 * limit), -1.0, "told once")


func test_a_word_ends_the_silence() -> void:
	_seconds_to_change(2.0 * _pulse.silent_after_seconds)
	_pulse.heard()
	assert_true(_pulse.tick(STEP))
	assert_false(_pulse.is_silent)


func test_waits_longer_than_the_time_between_two_answers() -> void:
	assert_gt(_pulse.silent_after_seconds, 2.0 * SessionClock.new().steady_seconds)


func test_starts_over_for_another_session() -> void:
	_seconds_to_change(2.0 * _pulse.silent_after_seconds)
	_pulse.reset()
	assert_false(_pulse.is_silent)
	assert_false(_pulse.tick(STEP))
