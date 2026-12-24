extends StoryScreenCase
## The note at Cold Acre and the story on the same strip, second by second:
## whenever it is read, no line of the story's is cut short. Time is the test's
## own and passes at once.

const NOTE_SCENE: PackedScene = preload("res://src/story/props/note_tag.tscn")
const TICK: float = 0.1
## When the director has each said after step `note` has begun, s.
const TELLING: Dictionary[StringName, float] = {
	&"note_walking": 0.5, &"note_seven": 6.1, &"still_alive": 10.7, &"day_twelve": 16.3,
}
const OVER: float = 32.0
## How long it is not quiet in the yard once its step has begun, s.
const FIGHTS: Array[float] = [0.0, 6.0, 10.0, 14.0, 20.0, 30.0]

var _note: NoteTag
var _now: float = 0.0
## How long each line was on the strip, s, and in what order they came.
var _shown: Dictionary[StringName, float] = {}
var _order: Array[StringName] = []


func after_each() -> void:
	if is_instance_valid(_note):
		_note.free()
	NetManager.clock.reset()
	super()


## A crew at `step`, with the note to be read, at the session's beginning.
func _begin(step: StringName) -> void:
	if is_instance_valid(_note):
		_note.free()
	_now = 1.0
	_set_clock()
	Story._messages.lines.forget()
	Story.state = StoryChapters.prepared(&"ch2")
	Story.change({&"step": step, &"note.tag": &"unread"})
	make_hud()
	parts.opening_card.hide()
	parts.printer.set_process(false)
	_note = NOTE_SCENE.instantiate()
	add_child(_note)
	_note.set_process(false)
	_shown.clear()
	_order.clear()


func _set_clock() -> void:
	var here: float = NetManager.local_time()
	NetManager.clock.reset()
	NetManager.clock.add_answer(here, _now, here)


func _tick() -> void:
	_now += TICK
	_set_clock()
	_note._process(TICK)
	parts.printer._process(TICK)
	var line: StoryLine = parts.printer.get_line()
	if line == null:
		return
	_shown[line.id] = _shown.get(line.id, 0.0) + TICK
	if _order.is_empty() or _order.back() != line.id:
		_order.append(line.id)


func _read() -> void:
	(_note.get_node("ReadHold") as Holdable).completed.emit(PackedInt32Array([1]))


func _hold_of(line: StringName) -> float:
	return ChapterData.named("ch2").get_line(line).hold_seconds


## Whether the hold is open then or not: one that was begun in time can end
## just as the step does.
func test_read_at_any_moment_of_the_telling_all_four_lines_stay_up() -> void:
	for tenths: int in range(0, 240, 5):
		_begin(&"note")
		for tick: int in roundi(OVER / TICK):
			for line: StringName in TELLING:
				if tick == roundi(TELLING[line] / TICK):
					Story.play_line(line, _now)
			if tick == tenths:
				_read()
			_tick()
		var what: String = "read %.1f s after it began" % (tenths * TICK)
		assert_eq(_order.slice(0, TELLING.size()), TELLING.keys(), what)
		for line: StringName in TELLING:
			assert_gte(_shown.get(line, 0.0), _hold_of(line) - 2.0 * TICK, "%s: %s" % [what, line])


func test_read_early_it_waits_for_pask_and_is_then_printed_in_full() -> void:
	for tenths: int in range(0, 80, 5):
		_begin(&"tile_yard")
		for tick: int in roundi(OVER / TICK):
			if tick == 10:
				Story.play_line(&"coats_gone", _now)
			if tick == tenths:
				_read()
			_tick()
		var what: String = "read %.1f s in" % (tenths * TICK)
		for line: StringName in [&"coats_gone", &"note_walking", &"note_seven"]:
			assert_gte(_shown.get(line, 0.0), _hold_of(line) - 2.0 * TICK, "%s: %s" % [what, line])


## Every way it is read, the reader sees it soon.
func test_read_with_nothing_else_to_print_it_comes_soon() -> void:
	for step: StringName in [&"house", &"wind"]:
		_begin(step)
		_read()
		for tick: int in roundi(2.0 / TICK):
			_tick()
		assert_eq(_order, [&"note_walking"] as Array[StringName], step)


func test_read_again_while_it_is_coming_it_comes_once() -> void:
	_begin(&"house")
	for tick: int in roundi(20.0 / TICK):
		if tick < 60 and tick % 10 == 0:
			_read()
		_tick()
	assert_eq(_order, [&"note_walking", &"note_seven"] as Array[StringName])
	assert_almost_eq(_shown[&"note_walking"], _hold_of(&"note_walking"), 0.3)


## The chapter's own steps and lines, played from the yard on by somebody who
## walks or runs and fights on the way: wherever Pask is with her lines as the
## note is read, it is told once.
func test_read_in_its_time_it_is_told_once_and_nothing_is_cut_short() -> void:
	for fight: float in FIGHTS:
		for way: AcrePlaythrough.Way in [AcrePlaythrough.Way.STRAIGHT, AcrePlaythrough.Way.HASTY]:
			_play_from_the_yard(way, fight)
			var what: String = "way %d, %.0f s of fighting" % [way, fight]
			var told: Array[StringName] = [&"coats_gone", &"one_of_them"]
			told.append_array(TELLING.keys())
			assert_eq(_order, told, what)
			for line: StringName in told:
				assert_gte(_shown.get(line, 0.0), _hold_of(line) - 2.0 * TICK, "%s: %s" % [what, line])


## A friend reads it as the coat is looked at: the copy that was still to come
## would only be in the way.
func test_a_copy_not_yet_begun_is_given_up_as_the_marks_are_found() -> void:
	_begin(&"tile_yard")
	_read()
	_tick()
	Story.change({&"step": &"marks"})
	for tick: int in roundi(5.0 / TICK):
		_tick()
	assert_eq(_order, [] as Array[StringName])


func _play_from_the_yard(way: AcrePlaythrough.Way, fight: float) -> void:
	var play: AcrePlaythrough = AcrePlaythrough.new()
	play.way = way
	play.play_to(&"tile_yard")
	var began: float = play.now
	var said: int = play.lines_said.size()
	_begin(&"tile_yard")
	while play.now < began + 120.0 and play.state.flag(&"step") != &"wind":
		play.is_restless = play.now <= began + fight
		play.tick()
		if play.state.flag(&"step") != Story.state.flag(&"step"):
			Story.change({&"step": play.state.flag(&"step")})
		_now = play.now - TICK
		_set_clock()
		while play.lines_said.size() > said:
			Story.play_line(play.lines_said[said], _now)
			said += 1
		if play.state.flag(&"note.tag") != Story.state.flag(&"note.tag"):
			_read()
		_tick()
