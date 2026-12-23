class_name LidPlace
extends RefCounted
## Where a lid is, worked out from the story and nothing else, so that it is
## the same on every peer and for whoever has just come. Pure.
##
## A vent that has a lid on it has the last word: what the story says of a
## lid being carried or lying about is older.

enum Kind { SLEDGE, CARRIED, GROUND, VENT }

const LIDS: Array[StringName] = [&"lid.a", &"lid.b", &"lid.c"]
const VENTS: Array[StringName] = [&"vent.two", &"vent.five", &"vent.six"]

var kind: Kind = Kind.SLEDGE
## On a VENT: which.
var vent: StringName = &""
## CARRIED: who has it.
var peer_id: int = 0
## On the GROUND: canonical.
var world_position: Vector3 = Vector3.ZERO
var yaw: float = 0.0


## `carry` is what the story says of the lid (Story.get_carry), or null.
static func of(lid_id: StringName, state: StoryState, carry: StoryCarry) -> LidPlace:
	var place: LidPlace = LidPlace.new()
	place.vent = vent_of(lid_id, state)
	if place.vent != &"":
		place.kind = Kind.VENT
	elif carry != null and carry.peer_id != 0:
		place.kind = Kind.CARRIED
		place.peer_id = carry.peer_id
	elif carry != null:
		place.kind = Kind.GROUND
		place.world_position = carry.world_position
		place.yaw = carry.yaw
	return place


## Whether somebody has a lid in their hands.
static func is_any_carried() -> bool:
	return LIDS.any(func(lid_id: StringName) -> bool:
		return of(lid_id, Story.state, Story.get_carry(lid_id)).kind == Kind.CARRIED)


## The vent lid `lid_id` is on, &"" for none. A covered vent that does not
## say by which lid has the first that is on no other.
static func vent_of(lid_id: StringName, state: StoryState) -> StringName:
	var unnamed: Array[StringName] = []
	var spare: Array[StringName] = LIDS.duplicate()
	for each: StringName in VENTS:
		if not has_lid(each, state):
			continue
		var on_it: StringName = state.flag(StringName(each + ".lid"))
		if on_it == lid_id:
			return each
		if on_it == &"":
			unnamed.append(each)
		spare.erase(on_it)
	var turn: int = spare.find(lid_id)
	return unnamed[turn] if turn >= 0 and turn < unnamed.size() else &""


static func has_lid(vent_id: StringName, state: StoryState) -> bool:
	var flag: StringName = state.flag(vent_id)
	return flag == StoryState.LID_SET or flag == StoryState.LID_LIDDED
