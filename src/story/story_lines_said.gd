class_name StoryLinesSaid
extends RefCounted
## The lines the host has had said, and those a guest is still waiting to
## start: it cannot tell when a line is due before it knows the host's clock.

## Every line begun, in order, each once.
var played: Array[StringName] = []
## The last line the host named, and its start, session s; &"" for none.
var last_id: StringName = &""
var last_starts_at: float = 0.0

## Named, but not begun: [id, starts_at] each.
var _waiting: Array[Array] = []


## The host has `line_id` said from `starts_at`. Told the same twice (a guest
## caught up again), it is said once.
func take(line_id: StringName, starts_at: float) -> void:
	if line_id == last_id and starts_at == last_starts_at:
		return
	last_id = line_id
	last_starts_at = starts_at
	_waiting.append([line_id, starts_at])


## Starts everything that was waiting. Call once times can be placed.
func start_waiting() -> void:
	while not _waiting.is_empty():
		var line: Array = _waiting.pop_front()
		_note(line[0])
		EventBus.story_line_started.emit(line[0], line[1])


## `line_ids` are all that has been said, whatever this peer had noted. What
## it still waits to start stays, and so does the last line, or a guest caught
## up again would start that twice.
func catch_up(line_ids: PackedStringArray) -> void:
	played.clear()
	for line_id: String in line_ids:
		_note(StringName(line_id))


func forget_waiting() -> void:
	_waiting.clear()


## Before another story, or the same one on another clock: nothing said yet.
func forget() -> void:
	forget_waiting()
	played.clear()
	last_id = &""
	last_starts_at = 0.0


func _note(line_id: StringName) -> void:
	if not played.has(line_id):
		played.append(line_id)
