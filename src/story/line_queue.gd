class_name LineQueue
extends RefCounted
## Which printed line comes next. Pure: one line at a time, each on the
## strip for its own time. Ordinary lines wait until fighting stops; urgent
## ones do not, and go ahead of them. Among equals the one due first goes
## first. Host only: everyone else is told what to print.


class Waiting:
	extends RefCounted
	var line: StoryLine
	var not_before: float

	func _init(waiting_line: StoryLine, earliest: float) -> void:
		line = waiting_line
		not_before = earliest


var _chapter: ChapterData
var _waiting: Array[Waiting] = []
## When the strip is free again, s on the session clock.
var _busy_until: float = -INF


func _init(chapter: ChapterData) -> void:
	_chapter = chapter


## Asks for a line, to start at `not_before` (s, session clock) or later. A
## line that is already waiting is not taken twice.
func add(line_id: StringName, not_before: float) -> void:
	var line: StoryLine = _chapter.get_line(line_id)
	if line == null:
		push_warning("Chapter %s has no line %s" % [_chapter.id, line_id])
		return
	for waiting: Waiting in _waiting:
		if waiting.line == line:
			return
	_waiting.append(Waiting.new(line, not_before))


## The line to print now, or an empty name. It counts as printed: ask once
## a tick and send what comes back.
func next(now: float, is_quiet: bool) -> StringName:
	if now < _busy_until:
		return &""
	var best: Waiting = null
	for waiting: Waiting in _waiting:
		if now < waiting.not_before or not (is_quiet or waiting.line.urgent):
			continue
		if best == null or _goes_before(waiting, best):
			best = waiting
	if best == null:
		return &""
	_waiting.erase(best)
	_busy_until = now + best.line.hold_seconds + _chapter.line_gap_seconds
	return best.line.id


## Nothing more is printed of what was asked for. Returns the names of those
## lines.
func drop_all() -> Array[StringName]:
	var dropped: Array[StringName] = []
	for waiting: Waiting in _waiting:
		dropped.append(waiting.line.id)
	_waiting.clear()
	return dropped


## Nothing is waiting and the last line is over (StoryFacts.lines_idle).
func is_idle(now: float) -> bool:
	return _waiting.is_empty() and now >= _busy_until


func _goes_before(one: Waiting, other: Waiting) -> bool:
	if one.line.urgent != other.line.urgent:
		return one.line.urgent
	return one.not_before < other.not_before
