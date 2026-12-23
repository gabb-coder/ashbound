class_name StoryLevel
extends Node3D
## Everything the story adds to the yard: the sledge with its lids and
## ammunition, the vents that get a lid, the Standing Men, the howls. Its
## parts take their looks from the story's state each by itself; this only
## brings them together with what stands in the yard in free roam, which
## they borrow and give back as they leave the tree.

## Every place the story speaks of is in this group, and says which it is
## with its `place_id`.
const PLACE_GROUP: StringName = &"story_place"
## What the sandbox lends: the light over each vent, and the ground.
const LIGHT_GROUP: StringName = &"vent_lights"
const GROUND_GROUP: StringName = &"arena_ground"
## How far from a vent its light may hang, m.
const LIGHT_NEAR: float = 1.5

var _ground: HotGround

@onready var _vents: Node3D = $Vents
@onready var _lids: Node3D = $Lids
@onready var _sledge: Sledge = $Sledge


func _ready() -> void:
	_ground = _find_ground()
	var vents: Dictionary[StringName, Vent] = {}
	for vent: Vent in _vents.get_children():
		vents[vent.place_id] = vent
		vent.take_over(_light_near(vent), _ground)
	for index: int in get_lid_count():
		var lid: Lid = get_lid(index)
		lid.vents = vents
		lid.rack = _sledge.get_rack(index)
		lid.settle()


func _exit_tree() -> void:
	if _ground != null:
		_ground.release()


## The place `id` (`sledge`, `peg`, `vent.two`), or null.
func get_place(id: StringName) -> Node3D:
	for node: Node in get_tree().get_nodes_in_group(PLACE_GROUP):
		if is_ancestor_of(node) and node.get(&"place_id") == id:
			return node as Node3D
	return null


func get_sledge() -> Sledge:
	return _sledge


func get_lid_count() -> int:
	return _lids.get_child_count()


## Lid number `index`: lid.a is the first.
func get_lid(index: int) -> Lid:
	return _lids.get_child(index) as Lid


## What can be held as `id` (`take.lid.a`, `set.vent.two`, `pack.vent.two`,
## `ammo`), or null.
func get_holdable(id: StringName) -> Holdable:
	for node: Node in get_tree().get_nodes_in_group(&"holdables"):
		if is_ancestor_of(node) and (node as Holdable).id == id:
			return node as Holdable
	return null


func _light_near(vent: Vent) -> Light3D:
	for node: Node in get_tree().get_nodes_in_group(LIGHT_GROUP):
		var light: Light3D = node as Light3D
		if light.global_position.distance_to(vent.global_position) <= LIGHT_NEAR:
			return light
	push_warning("No light burns over %s" % vent.place_id)
	return null


func _find_ground() -> HotGround:
	var box: CSGBox3D = get_tree().get_first_node_in_group(GROUND_GROUP) as CSGBox3D
	if box == null or not box.material is ShaderMaterial:
		push_warning("The story found no hot ground to put out")
		return null
	return HotGround.new(box, box.material)
