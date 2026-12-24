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
	for step: StringName in [&"house", &"marks", &"wind"]:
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
