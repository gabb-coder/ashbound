extends GutTest
## When a client asks the host for the time.

const STEP: float = 0.05

var _clock: SessionClock


func before_each() -> void:
	_clock = SessionClock.new()


func _asked_over(seconds: float, answer: bool) -> int:
	var asked: int = 0
	for _i: int in roundi(seconds / STEP):
		if _clock.tick(STEP):
			asked += 1
			if answer:
				_clock.answered()
	return asked


func test_asks_at_once() -> void:
	assert_true(_clock.tick(0.0))
	assert_false(_clock.tick(0.0))


func test_asks_often_until_it_has_enough_answers() -> void:
	assert_almost_eq(_asked_over(1.0, false), roundi(1.0 / _clock.settle_seconds), 1)


func test_slows_down_once_it_has_them() -> void:
	_asked_over(2.0, true)
	var steady: int = _asked_over(10.0 * _clock.steady_seconds, true)
	assert_almost_eq(steady, 10, 1)


func test_starts_over_for_another_session() -> void:
	_asked_over(2.0, true)
	_clock.reset()
	assert_true(_clock.tick(0.0))
	assert_almost_eq(_asked_over(0.5, false), 5, 1)
