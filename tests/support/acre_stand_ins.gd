class_name AcreStandIns
extends Node3D
## Chapter 2's things to hold E on, for a tree in which the farm has none yet:
## each a bare Holdable that answers the story as the real one does. Puts out
## only those that are missing, on every peer alike. Under the story level.

const HOLD_HEIGHT: float = 0.9
## Id: place, seconds, state key, what it must be, what it becomes.
const THINGS: Dictionary[StringName, Array] = {
	&"raise.three": [&"man.three", 2.5, &"man.three", &"down", &"up"],
	&"look.coat": [&"coat", 1.5, &"coat", &"unseen", &"seen"],
	&"read.tag": [&"man.tag", 1.0, &"note.tag", &"unread", &"read"],
}


## Gives `level` what it lacks, and returns the names of that.
static func fill(level: StoryLevel) -> PackedStringArray:
	var put: PackedStringArray = PackedStringArray()
	var stand_ins: AcreStandIns = AcreStandIns.new()
	for id: StringName in THINGS:
		if level.get_holdable(id) == null:
			stand_ins._put(id, level.get_place(THINGS[id][0]).position)
			put.append(id)
	level.add_child(stand_ins)
	return put


func _put(id: StringName, at: Vector3) -> void:
	var thing: Array = THINGS[id]
	var hold: Holdable = Holdable.new()
	hold.id = id
	hold.prompt = String(id)
	hold.seconds = thing[1]
	hold.is_open_to = func(_peer_id: int) -> bool: return Story.state.flag(thing[2]) == thing[3]
	hold.completed.connect(func(_peer_ids: PackedInt32Array) -> void:
		if Story.is_host() and Story.state.flag(thing[2]) == thing[3]:
			Story.change({thing[2]: thing[4]}))
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	hold.add_child(shape)
	hold.position = at + Vector3.UP * HOLD_HEIGHT
	add_child(hold)
