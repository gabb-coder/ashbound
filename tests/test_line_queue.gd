extends GutTest
## LineQueue: one line at a time, ordinary ones only in quiet.

var _queue: LineQueue


func before_each() -> void:
	var chapter: ChapterData = ChapterData.new()
	chapter.line_gap_seconds = 0.5
	chapter.lines = [
		_make(&"first", false), _make(&"second", false), _make(&"alarm", true),
	]
	_queue = LineQueue.new(chapter)


func _make(id: StringName, urgent: bool) -> StoryLine:
	var line: StoryLine = StoryLine.new()
	line.id = id
	line.urgent = urgent
	line.hold_seconds = 4.0
	return line


func test_nothing_is_said_when_nothing_was_asked() -> void:
	assert_eq(_queue.next(0.0, true), &"")
	assert_true(_queue.is_idle(0.0))


func test_a_line_waits_for_its_time() -> void:
	_queue.add(&"first", 10.0)
	assert_eq(_queue.next(9.9, true), &"")
	assert_false(_queue.is_idle(9.9))
	assert_eq(_queue.next(10.0, true), &"first")


func test_what_is_dropped_is_named_and_not_said() -> void:
	_queue.add(&"first", 0.0)
	_queue.add(&"alarm", 0.0)
	assert_eq(_queue.drop_all(), [&"first", &"alarm"] as Array[StringName])
	assert_eq(_queue.next(1.0, true), &"")
	assert_true(_queue.is_idle(1.0))


func test_one_at_a_time_with_a_pause_between() -> void:
	_queue.add(&"first", 0.0)
	_queue.add(&"second", 0.0)
	assert_eq(_queue.next(1.0, true), &"first", "in the order asked")
	assert_eq(_queue.next(1.0, true), &"", "not twice, nor two at once")
	assert_eq(_queue.next(5.4, true), &"", "still on the strip")
	assert_eq(_queue.next(5.5, true), &"second")


func test_the_line_due_first_goes_first() -> void:
	_queue.add(&"first", 3.0)
	_queue.add(&"second", 2.0)
	assert_eq(_queue.next(5.0, true), &"second")


func test_ordinary_lines_wait_until_fighting_stops() -> void:
	_queue.add(&"first", 0.0)
	for second: int in range(1, 60):
		assert_eq(_queue.next(second, false), &"")
	assert_false(_queue.is_idle(60.0))
	assert_eq(_queue.next(60.0, true), &"first")


func test_urgent_lines_do_not_wait_and_go_ahead() -> void:
	_queue.add(&"first", 0.0)
	_queue.add(&"alarm", 1.0)
	assert_eq(_queue.next(0.5, false), &"", "not before its time")
	assert_eq(_queue.next(2.0, true), &"alarm", "ahead of the older line")
	assert_eq(_queue.next(6.5, true), &"first")


func test_an_urgent_line_does_not_cut_one_off() -> void:
	_queue.add(&"first", 0.0)
	assert_eq(_queue.next(0.0, true), &"first")
	_queue.add(&"alarm", 0.0)
	assert_eq(_queue.next(1.0, false), &"")
	assert_eq(_queue.next(4.5, false), &"alarm")


func test_idle_only_once_the_last_line_is_over() -> void:
	_queue.add(&"first", 0.0)
	_queue.next(0.0, true)
	assert_false(_queue.is_idle(4.4))
	assert_true(_queue.is_idle(4.5))


func test_a_waiting_line_is_not_taken_twice() -> void:
	_queue.add(&"first", 0.0)
	_queue.add(&"first", 0.0)
	assert_eq(_queue.next(0.0, true), &"first")
	assert_eq(_queue.next(50.0, true), &"")


func test_an_unknown_line_blocks_nothing() -> void:
	_queue.add(&"nobody_wrote_this", 0.0)
	assert_true(_queue.is_idle(0.0))


func test_the_silence_after_a_line_is_broken_only_by_an_urgent_one() -> void:
	(_queue._chapter.get_line(&"first") as StoryLine).pause_after = 12.0
	_queue.add(&"first", 0.0)
	assert_eq(_queue.next(0.0, true), &"first")
	assert_true(_queue.is_idle(4.5), "over: what waits for the lines does not wait for silence")
	_queue.add(&"second", 0.0)
	assert_eq(_queue.next(16.4, true), &"", "twelve seconds from when it is gone")
	_queue.add(&"alarm", 0.0)
	assert_eq(_queue.next(16.4, true), &"alarm")
	assert_eq(_queue.next(20.9, true), &"second", "and the silence is broken for good")


func test_a_line_of_one_step_goes_with_it() -> void:
	_queue.add(&"first", 0.0, &"yard")
	_queue.add(&"second", 0.0)
	assert_eq(_queue.drop_outside(&"yard"), [] as Array[StringName])
	assert_eq(_queue.drop_outside(&"marks"), [&"first"] as Array[StringName])
	assert_eq(_queue.next(1.0, true), &"second")
	assert_eq(_queue.next(10.0, true), &"")
