extends GutTest
## The shipped room timings have to fit each other.

var _settings: RoomSettings = load("res://src/net/rooms/default_rooms.tres")


func test_a_joiner_outwaits_the_slowest_host_and_one_failed_poll() -> void:
	# The hello comes just after a poll. The next one times out, the one after
	# that finds it, and then the offer is gathered and polled for.
	var slowest: float = (
		_settings.drowsy_poll_seconds + _settings.poll_seconds + _settings.gather_seconds
		+ _settings.poll_seconds
	)
	assert_gt(_settings.answer_wait_seconds, slowest)
	var after_a_fast_failure: float = slowest + _settings.idle_poll_seconds
	assert_gt(_settings.answer_wait_seconds, after_a_fast_failure)


func test_a_waiting_joiners_hello_is_never_too_old() -> void:
	assert_gt(_settings.max_hello_age(), _settings.hello_repeat_seconds)


func test_a_repeated_hello_is_answered_even_if_the_one_before_was_read_late() -> void:
	assert_gt(_settings.hello_repeat_seconds - _settings.poll_seconds, _settings.min_reply_seconds)


func test_there_is_time_to_link_up_after_an_answer_was_lost() -> void:
	# The offer is taken, answered in vain, answered again, and that is read.
	var answered: float = (
		_settings.gather_seconds + _settings.hello_repeat_seconds + _settings.poll_seconds
	)
	assert_gt(_settings.link_seconds, 2.0 * answered)


func test_the_host_holds_a_seat_longer_than_the_joiner_tries() -> void:
	# The joiner starts counting after a poll and the offer's gathering.
	assert_gt(
		_settings.seat_hold_seconds,
		_settings.link_seconds + _settings.poll_seconds + _settings.gather_seconds
	)


func test_retries_wait_longer_each_time_up_to_a_limit() -> void:
	assert_eq(_settings.retry_delay(1), _settings.retry_seconds)
	assert_eq(_settings.retry_delay(2), 2.0 * _settings.retry_seconds)
	assert_eq(_settings.retry_delay(50), _settings.max_retry_seconds)
