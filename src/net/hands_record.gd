class_name HandsRecord
extends RefCounted
## Host: since when each player's hands have been at something in the story,
## or free again: holding E on a thing or carrying a lid, by the host's own
## word (/root/Story). For ClaimJudge, since nobody fires with full hands.
## Times are s on the session clock.

## Times within this of a change count for the player, s: they hear of it
## later than it is made, and what they ask for takes its time as well. The
## rifle takes about as long to come up. Hands free for no longer than this,
## as between taking a lid and carrying it, were not free.
const SLACK: float = 0.25


class Times:
	extends RefCounted
	var are_full: bool = false
	var full_since: float = INF
	var free_since: float = -INF


var _times: Dictionary[int, Times] = {}


## Follows what the story says of everyone's hands from now on. It does not
## say so of each when it is given up, or left for a session or by the end of
## one: there everybody's are free.
func listen() -> void:
	EventBus.story_hold_changed.connect(_on_story_hold_changed)
	EventBus.story_carry_changed.connect(_on_story_carry_changed)
	EventBus.story_loaded.connect(_forget_everyone)
	EventBus.world_kind_changed.connect(_forget_everyone.unbind(1))
	EventBus.session_started.connect(_forget_everyone)
	EventBus.session_ended.connect(_forget_everyone.unbind(1))


## The hands of `peer_id` are full, or free, as of `now`.
func note(peer_id: int, are_full: bool, now: float) -> void:
	if not _times.has(peer_id):
		if not are_full:
			return
		_times[peer_id] = Times.new()
	var times: Times = _times[peer_id]
	if times.are_full == are_full:
		return
	times.are_full = are_full
	if not are_full:
		times.free_since = now
	elif now - times.free_since > SLACK:
		times.full_since = now


## Whether `peer_id` had their hands free, so could fire, at `time`.
func were_free_at(peer_id: int, time: float) -> bool:
	var times: Times = _times.get(peer_id)
	if times == null or time < times.full_since + SLACK:
		return true
	return not times.are_full and time > times.free_since - SLACK


func forget_peer(peer_id: int) -> void:
	_times.erase(peer_id)


func _forget_everyone() -> void:
	_times.clear()


func _on_story_hold_changed(
	_id: StringName, peer_ids: PackedInt32Array, _started_at: float, _ends_at: float,
	_completed: bool,
) -> void:
	_look(peer_ids)


func _on_story_carry_changed(
	_lid_id: StringName, peer_id: int, _world_position: Vector3, _yaw: float
) -> void:
	_look([peer_id])


## Whoever is not named in a change may have been let go by it.
func _look(peer_ids: PackedInt32Array) -> void:
	var now: float = NetManager.session_time()
	for peer_id: int in _times:
		note(peer_id, Story.has_hands_full(peer_id), now)
	for peer_id: int in peer_ids:
		note(peer_id, Story.has_hands_full(peer_id), now)
