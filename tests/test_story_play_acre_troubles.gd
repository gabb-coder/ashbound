extends AcrePlayCase
## Chapter 2 played through without the game, and at each of its steps: all of
## them falling, going away or parting, the animals killed, the host leaving.
## Whatever it is, the chapter ends, with all that is to be said.

## Doing things in their order, and the last of them first.
const ORDERS: Array[AcrePlaythrough.Way] = [
	AcrePlaythrough.Way.STRAIGHT, AcrePlaythrough.Way.NOTE_FIRST,
]
## How far from a man those who wake at him lie at most, m.
const WAKE_REACH: float = 8.0
## How long into a step the host leaves, and the clock of whoever plays on, s.
const LEFT: Array[Vector2] = [Vector2(0.0, 9000.0), Vector2(7.0, 2.0), Vector2(25.0, 9000.0)]


## At each step, everybody goes a long way off for a while; then all but one
## do, or stand at the farm, or at the man with the note, and stay there.
func test_a_crew_far_away_or_split_in_two_never_stalls() -> void:
	var places: ChapterPlaces = ChapterData.named("ch2").places
	var elsewhere: Dictionary[String, Vector3] = {
		"in the yard": Vector3.ZERO, "at the farm": places.at[&"farm"],
		"at the note": places.at[&"man.tag"],
	}
	for way: AcrePlaythrough.Way in ORDERS:
		for step: StringName in STEP_ORDER.slice(0, -1):
			var play: AcrePlaythrough = _play(way)
			play.play_to(step)
			play.at = Vector3(900.0, 0.0, 0.0)
			play.way = AcrePlaythrough.Way.STILL
			play.play_for(100.0)
			play.way = way
			_assert_ends(play, "way %d, all away from %s" % [way, step])
			assert_eq(play.lines_said, LINES, "way %d, all away from %s" % [way, step])
			for where: String in elsewhere:
				play = _play(way)
				play.play_to(step)
				play.mates = [elsewhere[where]]
				var what: String = "way %d, from %s one %s" % [way, step, where]
				_assert_ends(play, what)
				assert_eq(play.lines_said, LINES, what)
				assert_eq(play.steps_seen, STEP_ORDER, what)


func test_all_animals_killed_at_any_step_changes_nothing() -> void:
	for way: AcrePlaythrough.Way in ORDERS:
		for step: StringName in STEP_ORDER.slice(0, -1):
			var play: AcrePlaythrough = _play(way)
			play.play_to(step)
			for animal: StringName in ANIMALS:
				play.state.apply({animal: &"killed"})
			_assert_ends(play, "way %d, all dead at %s" % [way, step])
			assert_eq(play.lines_said, LINES)
			assert_does_not_have(play.orders, NOISE)


## At each step, everyone falls, at the start of it and some way in.
func test_everybody_falling_at_any_step_still_ends_the_chapter() -> void:
	for way: AcrePlaythrough.Way in WAYS:
		for step: StringName in STEP_ORDER.slice(0, -1):
			for wait: float in [0.0, 12.0]:
				var play: AcrePlaythrough = _play(way)
				play.play_to(step)
				play.play_for(wait)
				play.fall()
				var what: String = "way %d, %s, %d s in" % [way, step, wait]
				_assert_ends(play, what)
				assert_eq(play.lines_said, LINES, what)


## They fight on in the yard for up to a minute after the note was read, by
## whichever way they came to it, and perhaps once more as the wind rises. Pask
## waits until it is over, and the end waits for her.
func test_a_long_fight_after_the_reading_costs_no_line() -> void:
	for way: AcrePlaythrough.Way in [AcrePlaythrough.Way.STRAIGHT, AcrePlaythrough.Way.HASTY]:
		for in_the_wind: float in [0.0, 30.0]:
			for fight: float in range(0, 61, 5):
				var play: AcrePlaythrough = _play(way)
				play.play_to(&"tile_yard")
				play.is_restless = true
				while play.state.flag(&"note.tag") != &"read":
					play.tick()
				play.play_for(fight)
				play.is_restless = false
				play.play_to(&"wind")
				play.is_restless = in_the_wind > 0.0
				play.play_for(in_the_wind)
				play.is_restless = false
				var what: String = "way %d, %.0f s and %.0f s of it" % [way, fight, in_the_wind]
				_assert_ends(play, what)
				assert_eq(play.lines_said, LINES, what)
				assert_eq(play.lines_dropped, [] as Array[StringName], what)
				var last: StoryLine = play.chapter.get_line(LINES.back())
				assert_gte(
					play.now - play.line_times[last.id], last.hold_seconds, "%s: read to the end" % what)


func test_whoever_falls_wakes_at_the_last_man_who_stands() -> void:
	var play: AcrePlaythrough = _play()
	var woken: Dictionary[StringName, StringName] = {
		&"fallen_man": &"man.two", &"uphill": &"man.three", &"house": &"man.ledge",
		&"marks": &"man.ledge", &"wind": &"man.ledge",
	}
	for step: StringName in woken:
		assert_true(play.play_to(step), step)
		play.fall()
		play.play_for(AcrePlaythrough.FALLEN_SECONDS + 0.05)
		assert_lt(play.distance_to(woken[step]), WAKE_REACH, "%s: %s" % [step, play.at])


## Those who ran past him wake at the last one they came by, not at him.
func test_he_is_no_place_to_wake_at_while_he_lies() -> void:
	var play: AcrePlaythrough = _play()
	play.hesitates = 1000.0
	play.play_to(&"fallen_man")
	play.play_for(20.0)
	play.fall()
	play.play_for(AcrePlaythrough.FALLEN_SECONDS + 0.05)
	assert_lt(play.distance_to(&"man.two"), WAKE_REACH)


func test_every_step_can_be_started_from_and_finished() -> void:
	for way: AcrePlaythrough.Way in WAYS:
		for index: int in STEP_ORDER.size() - 1:
			var play: AcrePlaythrough = _play(way)
			play.state.apply(play.chapter.first_step().enter_changes)
			play.state.apply({&"step": STEP_ORDER[index]})
			play.at = StoryStarts.start_point(play.chapter, play.state, 0)
			assert_true(play.play_to(STEP_ORDER[index + 1], LONG_ENOUGH),
				"way %d from %s" % [way, STEP_ORDER[index]])


## A guest carries on from its copy with a clock behind the old one, or ahead
## of it, and wakes at the last place reached.
func test_a_host_leaving_at_any_moment_leaves_a_chapter_that_ends() -> void:
	for way: AcrePlaythrough.Way in ORDERS:
		for step: StringName in STEP_ORDER.slice(0, -1):
			for left: Vector2 in LEFT:
				var play: AcrePlaythrough = _play(way)
				play.play_to(step)
				play.play_for(left.x)
				play.change_host(left.y)
				var what: String = "way %d, %s, %d s in, clock %d" % [way, step, left.x, left.y]
				_assert_ends(play, what)
				assert_eq(play.lines_said, LINES, what)
