class_name AcrePlayCase
extends GutTest
## Shared by the tests that play Chapter 2 without the game (AcrePlaythrough).

const STEP_ORDER: Array[StringName] = [
	&"walk_out", &"fallen_man", &"uphill", &"house", &"tile_yard", &"marks", &"note", &"wind",
	&"end_card",
]
## All that is said, in the one order in which it makes sense.
const LINES: Array[StringName] = [
	&"too_far", &"coats_gone", &"one_of_them", &"note_walking", &"note_seven",
	&"still_alive", &"day_twelve",
]
const WAYS: Array[AcrePlaythrough.Way] = [
	AcrePlaythrough.Way.STRAIGHT, AcrePlaythrough.Way.HASTY, AcrePlaythrough.Way.NOTE_FIRST,
	AcrePlaythrough.Way.COAT_FIRST,
]
const ANIMALS: Array[StringName] = [&"fetcher.7", &"fetcher.8", &"fetcher.9"]
const NOISE: String = "Make a noise somewhere else."
const LONG_ENOUGH: float = 900.0


func _play(way: AcrePlaythrough.Way = AcrePlaythrough.Way.STRAIGHT) -> AcrePlaythrough:
	var play: AcrePlaythrough = AcrePlaythrough.new()
	play.way = way
	return play


func _assert_ends(play: AcrePlaythrough, what: String) -> void:
	assert_true(
		play.play_to(&"end_card", LONG_ENOUGH), "%s: stopped at %s" % [what, play.state.flag(&"step")])
