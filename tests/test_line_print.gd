extends GutTest
## A printed line letter by letter, and how cards come and go. Pure.

const TEXT: String = "Walk softly. Count."


func _line(per_tick: int = 3) -> LinePrint:
	return LinePrint.new(TEXT, 10.0, per_tick)


func test_letters_come_out_at_their_speed_and_stop_at_the_end() -> void:
	var line: LinePrint = _line()
	assert_eq(line.letters_at(-1.0), 0)
	assert_eq(line.letters_at(0.0), 0)
	assert_eq(line.letters_at(0.55), 5)
	assert_false(line.is_done_at(1.85))
	assert_true(line.is_done_at(1.95))
	assert_eq(line.letters_at(60.0), TEXT.length())


func test_ticks_once_for_every_few_letters() -> void:
	var line: LinePrint = _line()
	var ticks: int = 0
	for letters: int in TEXT.length():
		ticks += int(line.ticks_between(letters, letters + 1))
	# 19 letters by threes are 7, of which the fifth falls on the gap.
	assert_eq(ticks, 6)
	assert_false(line.ticks_between(4, 4), "nothing came out")


func test_a_long_frame_ticks_once() -> void:
	assert_true(_line().ticks_between(0, TEXT.length()))


func test_moving_over_a_gap_is_silent() -> void:
	var line: LinePrint = _line(1)
	assert_true(line.ticks_between(3, 4))
	assert_false(line.ticks_between(4, 5), "the space after Walk")


func test_a_card_comes_stays_and_goes() -> void:
	assert_eq(CardFade.level(0.0, 1.0, 2.0, 1.0), 0.0)
	assert_almost_eq(CardFade.level(0.5, 1.0, 2.0, 1.0), 0.5, 0.001)
	assert_eq(CardFade.level(2.0, 1.0, 2.0, 1.0), 1.0)
	assert_almost_eq(CardFade.level(3.5, 1.0, 2.0, 1.0), 0.5, 0.001)
	assert_eq(CardFade.level(9.0, 1.0, 2.0, 1.0), 0.0)
	assert_false(CardFade.is_over(3.9, 1.0, 2.0, 1.0))
	assert_true(CardFade.is_over(4.0, 1.0, 2.0, 1.0))
