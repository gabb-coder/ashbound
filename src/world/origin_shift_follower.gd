class_name OriginShiftFollower
extends Node
## Add as a child of any Node3D that lives in the world. When the local origin
## moves, the parent is moved by the opposite amount so it stays put in
## canonical world space.
##
## The physics engine is told at once where every static body, area and CSG
## shape below the parent now is, so a ray cast later in the same tick (a
## player who fires on the step that moved the origin) meets them where they
## are. It takes the new place of a CharacterBody3D only at the next tick.


func _ready() -> void:
	EventBus.world_origin_shifted.connect(_on_world_origin_shifted)


func _on_world_origin_shifted(shift: Vector3) -> void:
	var parent: Node3D = get_parent() as Node3D
	if parent != null:
		parent.global_position -= shift
		_place_colliders(parent)


## Passes on the transform of every collider from `node` down, which would
## otherwise wait until the end of the tick.
func _place_colliders(node: Node) -> void:
	if node is CollisionObject3D or node is CSGShape3D:
		(node as Node3D).force_update_transform()
	for child: Node in node.get_children():
		_place_colliders(child)
