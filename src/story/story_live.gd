class_name StoryLive
extends RefCounted
## What is going on in the story this moment, by peer id, as this peer knows
## it: who holds what, and who carries which lid. It belongs to the session
## and the scene, not to the story (StoryState), so it is never saved. Only
## the host's word goes into it (/root/Story).

var _holds: Dictionary[StringName, StoryHold] = {}
var _carries: Dictionary[StringName, StoryCarry] = {}


func get_hold(id: StringName) -> StoryHold:
	return _holds.get(id)


func get_carry(lid_id: StringName) -> StoryCarry:
	return _carries.get(lid_id)


func hold_ids() -> Array[StringName]:
	return _holds.keys()


func carry_ids() -> Array[StringName]:
	return _carries.keys()


## The lid `peer_id` carries, &"" for none.
func carried_by(peer_id: int) -> StringName:
	for lid_id: StringName in _carries:
		if peer_id != 0 and _carries[lid_id].peer_id == peer_id:
			return lid_id
	return &""


func is_holding(peer_id: int, id: StringName) -> bool:
	return _holds.has(id) and _holds[id].peer_ids.has(peer_id)


## Whether `peer_id` is at a hold, or carries a lid.
func has_hands_full(peer_id: int) -> bool:
	for id: StringName in _holds:
		if is_holding(peer_id, id):
			return true
	return carried_by(peer_id) != &""


## `peer_ids` empty, or `completed`, ends the hold.
func take_hold(
	id: StringName, peer_ids: PackedInt32Array, started_at: float, ends_at: float, completed: bool
) -> void:
	if peer_ids.is_empty() or completed:
		_holds.erase(id)
	else:
		_holds[id] = StoryHold.new(peer_ids, started_at, ends_at)
	EventBus.story_hold_changed.emit(id, peer_ids, started_at, ends_at, completed)


func take_carry(lid_id: StringName, peer_id: int, world_position: Vector3, yaw: float) -> void:
	_carries[lid_id] = StoryCarry.new(peer_id, world_position, yaw)
	EventBus.story_carry_changed.emit(lid_id, peer_id, world_position, yaw)


## Every hold is over, let go.
func end_holds() -> void:
	for id: StringName in hold_ids():
		take_hold(id, PackedInt32Array(), 0.0, 0.0, false)


## The holds end, and every lid is where it was before anyone took it. That
## is told nobody: what shows the lids is being made afresh.
func forget() -> void:
	end_holds()
	_carries.clear()
