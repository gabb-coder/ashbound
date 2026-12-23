extends StoryDirectorCase
## StoryDirector taking a story over from a host who has left, at every step
## and at moments spread over it: it never stalls, says no line twice and
## leaves none out, and brings back only the fights still to be had.

## A clock behind the old one, and one ahead of it, s.
const CLOCKS: Array[float] = [3.0, 9000.0]


func before_each() -> void:
	super.before_each()
	_player(HOST, PLACES[&"sledge"] + Vector3(2.0, 0.0, 0.0))


func test_a_new_host_at_any_moment_plays_it_to_the_end() -> void:
	for step: StringName in STEP_ORDER.slice(0, -1):
		for wait: float in [0.0, 5.0, 12.0, 24.0, 40.0]:
			for clock: float in CLOCKS:
				_start_over()
				_play_to(step)
				_play_for(wait)
				var moment: String = "%s, %d s in, clock %d" % [step, wait, clock]
				_change_host(clock)
				assert_true(_play_to(&"end_card"), moment)
				for line: StoryLine in chapter.lines:
					assert_eq(said.count(line.id), 1, "%s: %s" % [moment, line.id])


func test_a_host_changing_at_every_step_plays_it_to_the_end() -> void:
	for step: StringName in STEP_ORDER:
		assert_true(_play_to(step), step)
		_play_for(4.0)
		_change_host(now * 0.5)
	assert_eq(said.size(), chapter.lines.size(), "%s" % [said])


func test_an_end_card_stays_the_end() -> void:
	assert_true(_play_to(&"end_card"))
	steps.clear()
	_change_host(3.0)
	_play_for(20.0)
	assert_eq(steps.size(), 0)
	assert_eq([packs.calls.size(), peg.times_told], [0, 0])


func test_the_fight_at_a_vent_not_sealed_comes_again() -> void:
	assert_true(_play_until(&"vent.two", &"set"))
	Story.change({&"vent.two.packed": 0.5})
	_play_for(3.0)
	_change_host(3.0)
	_tick()
	assert_eq(Story.state.flag(&"vent.two"), &"open", "its lid is back on the sledge")
	assert_eq(Story.state.flag(&"vent.two.lid"), &"")
	assert_eq(Story.state.get_value(&"vent.two.packed"), 0.5)
	assert_eq(packs.calls.size(), 0)
	assert_true(_play_until(&"vent.two", &"set"))
	assert_eq(packs.calls.size(), 1)
	assert_eq(fired.count(&"clang"), 1)


func test_the_fight_at_a_sealed_vent_does_not_come_again() -> void:
	packs.fight_seconds = 300.0
	assert_true(_play_until(&"vent.two", &"lidded"))
	_change_host(3.0)
	assert_true(_play_to(&"lid_five", 10.0), "nobody is left to wait for")
	assert_eq(packs.calls.size(), 0)


func test_peg_falls_afresh_for_a_new_host() -> void:
	assert_true(_play_until(&"cue.peg_falls", &"fired"))
	_play_for(2.0)
	_change_host(3.0)
	_tick()
	assert_eq(peg.times_told, 1)
	assert_true(_play_to(&"end_card", 20.0))


func test_peg_once_down_is_not_told_to_fall_again() -> void:
	assert_true(_play_until(&"peg", &"down"))
	_change_host(3.0)
	_play_for(3.0)
	assert_eq(peg.times_told, 0)


func _start_over() -> void:
	said.clear()
	now = 100.0
	Story.state = StoryState.new_story(&"ch1")
	Story._messages.live.forget()
	Story._messages.lines.forget()
	_put_level()
