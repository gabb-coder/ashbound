class_name StubStoryPacks
extends StoryPacks
## A StoryPacks without animals, for tests of what calls them: it keeps every
## call, and a fight lasts as long as it is told. Its time is given to it.

## How long a pack that has come fights before the last of it turns, s.
var fight_seconds: float = 30.0
## Each call: [den, ring, numbers, health share, delay, when].
var calls: Array[Array] = []
var times_sent_home: int = 0
var now: float = 0.0

## [number, when it comes] of those on their way.
var _coming: Array[Array] = []
## When each of those here turns for home.
var _turns_at: Dictionary[int, float] = {}
var _busy_at: float = 0.0


func _physics_process(_delta: float) -> void:
	pass


func call_pack(
	den_index: int, ring_position: Vector3, roster_numbers: PackedInt32Array,
	health_share: float = 1.0, delay: float = 0.0
) -> void:
	calls.append([den_index, ring_position, roster_numbers, health_share, delay, now])
	for number: int in roster_numbers:
		_coming.append([number, now + delay])


func waiting_count() -> int:
	return _coming.size()


func is_quiet() -> bool:
	return _turns_at.is_empty() and not _coming.any(
		func(coming: Array) -> bool: return coming[1] <= now
	)


func quiet_for() -> float:
	return now - _busy_at if is_quiet() else 0.0


func send_home_all() -> void:
	times_sent_home += 1
	_coming.clear()
	_turns_at.clear()


## Goes on to `to`, s.
func pass_time(to: float) -> void:
	if not is_quiet():
		_busy_at = to
	now = to
	for coming: Array in _coming.duplicate():
		if coming[1] <= now:
			_coming.erase(coming)
			_turns_at[coming[0]] = now + fight_seconds
			report.call(coming[0], MET)
	for number: int in _turns_at.keys():
		if _turns_at[number] <= now:
			_turns_at.erase(number)
			gave_up.emit(number)
