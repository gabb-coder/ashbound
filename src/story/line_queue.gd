class_name LineQueue
extends RefCounted
## Which printed line comes next. Pure: one line at a time, each on the
## strip for its own time. Ordinary lines wait until fighting stops; urgent
## ones do not, and go ahead of them. Among equals the one due first goes
## first. A line can ask for silence after it, which only an urgent one
## breaks, and can belong to one step only. Host only: everyone else is told
## what to print.


class Waiting:
	extends RefCounted
	var line: StoryLine
	var not_before: float
	var only_in: StringName

	func _init(waiting_line: StoryLine, earliest: float, step: StringName) -> void:
		line = waiting_line
		not_before = earliest
		only_in = step


var _chapter: ChapterData
var _waiting: Array[Waiting] = []
## When the strip is free again, s on the session clock.
var _busy_until: float = -INF
## When the silence after the last line is over, s on the session clock.
var _silent_until: float = -INF


func _init(chapter: ChapterData) -> void:
	_chapter = chapter


## Asks for a line, to start at `not_before` (s, session clock) or later, and
## only during the step `only_in` if that is given. A line that is already
## waiting is not taken twice.
func add(line_id: StringName, not_before: float, only_in: StringName = &"") -> void:
	var line: StoryLine = _chapter.get_line(line_id)
	if line == null:
		push_warning("Chapter %s has no line %s" % [_chapter.id, line_id])
		return
	for waiting: Waiting in _waiting:
		if waiting.line == line:
			return
	_waiting.append(Waiting.new(line, not_before, only_in))


## The line to print now, or an empty name. It counts as printed: ask once
## a tick and send what comes back.
func next(now: float, is_quiet: bool) -> StringName:
	if now < _busy_until:
		return &""
	var best: Waiting = null
	for waiting: Waiting in _waiting:
		var is_its_turn: bool = waiting.line.urgent or (is_quiet and now >= _silent_until)
		if now < waiting.not_before or not is_its_turn:
			continue
		if best == null or _goes_before(waiting, best):
			best = waiting
	if best == null:
		return &""
	_waiting.erase(best)
	_busy_until = now + best.line.hold_seconds + _chapter.line_gap_seconds
	_silent_until = _busy_until + best.line.pause_after
	return best.line.id


## Nothing more is printed of what was asked for. Returns the names of those
## lines.
func drop_all() -> Array[StringName]:
	return _drop(func(_waiting_line: Waiting) -> bool: return true)


## The crew is at `step`: lines that belong to another are not printed any
## more. Returns their names.
func drop_outside(step: StringName) -> Array[StringName]:
	return _drop(func(waiting: Waiting) -> bool:
		return waiting.only_in != &"" and waiting.only_in != step)


## Nothing is waiting and the last line is over (StoryFacts.lines_idle). The
## silence after it does not count: nobody can tell it from the rest.
func is_idle(now: float) -> bool:
	return _waiting.is_empty() and now >= _busy_until


func _goes_before(one: Waiting, other: Waiting) -> bool:
	if one.line.urgent != other.line.urgent:
		return one.line.urgent
	return one.not_before < other.not_before


func _drop(is_unwanted: Callable) -> Array[StringName]:
	var dropped: Array[StringName] = []
	for waiting: Waiting in _waiting.duplicate():
		if is_unwanted.call(waiting):
			_waiting.erase(waiting)
			dropped.append(waiting.line.id)
	return dropped
