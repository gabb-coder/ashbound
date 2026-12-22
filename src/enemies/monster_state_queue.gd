class_name MonsterStateQueue
extends RefCounted
## A client's copy of a monster is told each state the host enters before it
## should show it: the host stamps a state with when it starts (session s),
## and the client draws the host's moment `view`, which runs behind. This
## holds those states until the view reaches them, then hands them over in
## the order they start, so every peer goes through the same sequence at the
## same host moments. One that arrives after the view has passed its start
## is handed over at once; its lateness is the view minus its start.
##
## Pure: holds no scene references.


## One state as the host started it. See MonsterStateId for what `param` and
## `aux` carry in each state.
class Entry:
	extends RefCounted
	## A MonsterStateId.Id.
	var state: int = MonsterStateId.Id.ROAM
	## When it starts, host moment on the session clock, s.
	var started_at: float = 0.0
	var param: Vector3 = Vector3.ZERO
	var aux: int = 0

	func _init(new_state: int, new_started_at: float, new_param: Vector3, new_aux: int) -> void:
		state = new_state
		started_at = new_started_at
		param = new_param
		aux = new_aux


var _entries: Array[Entry] = []


## Holds a state until the view reaches `started_at` (session s). States
## with numbers that cannot be real are dropped. Two that start at the same
## moment keep the order they came in.
func push(state: int, started_at: float, param: Vector3, aux: int) -> void:
	if not is_finite(started_at) or not param.is_finite():
		return
	var index: int = _entries.size()
	while index > 0 and _entries[index - 1].started_at > started_at:
		index -= 1
	_entries.insert(index, Entry.new(state, started_at, param, aux))


## Takes out every state that has started by `view` (session s), the one
## that started first first.
func take_due(view: float) -> Array[Entry]:
	var due: Array[Entry] = []
	while not _entries.is_empty() and _entries[0].started_at <= view:
		due.append(_entries.pop_front())
	return due


## How many states are waiting.
func size() -> int:
	return _entries.size()


func clear() -> void:
	_entries.clear()
