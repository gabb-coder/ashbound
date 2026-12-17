class_name ReverbZone
extends Node3D
## A box of space with its own reverberation: under an arch, between walls,
## inside a room. The listener hears the zone they stand in; where zones
## overlap, the one with the higher priority.

const GROUP: StringName = &"reverb_zones"

@export var reverb: ReverbSettings
## Width, height and depth of the box around this node, m.
@export var size: Vector3 = Vector3(6.0, 4.0, 6.0)
@export var priority: int = 0


func _enter_tree() -> void:
	add_to_group(GROUP)


## Whether `point` (local scene space) is inside the box.
func contains(point: Vector3) -> bool:
	var inside: Vector3 = to_local(point).abs()
	return inside.x <= size.x / 2.0 and inside.y <= size.y / 2.0 and inside.z <= size.z / 2.0


## The zone `point` is in, or null out in the open.
static func find_at(tree: SceneTree, point: Vector3) -> ReverbZone:
	var found: ReverbZone = null
	for node: Node in tree.get_nodes_in_group(GROUP):
		var zone: ReverbZone = node as ReverbZone
		if zone == null or not zone.contains(point):
			continue
		if found == null or zone.priority > found.priority:
			found = zone
	return found
