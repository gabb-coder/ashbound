class_name HealthSignalLog
extends RefCounted
## Test-only: notes what the EventBus raises about player health, with the
## sounds and hit signals around it, in the order raised. Each entry is the
## signal's name followed by its arguments.

const SIGNALS: Array[StringName] = [
	&"noise_made", &"player_health_changed", &"player_hurt", &"player_condition_changed",
	&"player_downed", &"player_revived", &"player_died", &"player_respawned",
	&"revive_progress_changed", &"damage_dealt", &"enemy_killed",
]

var entries: Array[Array] = []
var _notes: Dictionary[StringName, Callable] = {}


func start() -> void:
	var by_arity: Array[Callable] = [_note_0, _note_1, _note_2, _note_3, _note_4]
	for signal_name: StringName in SIGNALS:
		_notes[signal_name] = by_arity[_arity(signal_name)].bind(signal_name)
		EventBus.connect(signal_name, _notes[signal_name])


func stop() -> void:
	for signal_name: StringName in _notes:
		EventBus.disconnect(signal_name, _notes[signal_name])
	_notes.clear()


func clear() -> void:
	entries.clear()


## The names of what was raised, in order.
func names() -> Array[StringName]:
	var raised: Array[StringName] = []
	for entry: Array in entries:
		raised.append(entry[0])
	return raised


## The arguments of each `signal_name` raised, in order.
func of(signal_name: StringName) -> Array[Array]:
	var found: Array[Array] = []
	for entry: Array in entries:
		if entry[0] == signal_name:
			found.append(entry.slice(1))
	return found


func _arity(signal_name: StringName) -> int:
	for info: Dictionary in EventBus.get_signal_list():
		if info["name"] == signal_name:
			return (info["args"] as Array).size()
	return 0


func _note_0(signal_name: StringName) -> void:
	entries.append([signal_name])


func _note_1(a: Variant, signal_name: StringName) -> void:
	entries.append([signal_name, a])


func _note_2(a: Variant, b: Variant, signal_name: StringName) -> void:
	entries.append([signal_name, a, b])


func _note_3(a: Variant, b: Variant, c: Variant, signal_name: StringName) -> void:
	entries.append([signal_name, a, b, c])


func _note_4(a: Variant, b: Variant, c: Variant, d: Variant, signal_name: StringName) -> void:
	entries.append([signal_name, a, b, c, d])
