class_name OriginShiftFollower
extends Node
## Add as a child of any Node3D that lives in the world. When the local origin
## moves, the parent is moved by the opposite amount so it stays put in
## canonical world space.


func _ready() -> void:
	EventBus.world_origin_shifted.connect(_on_world_origin_shifted)


func _on_world_origin_shifted(shift: Vector3) -> void:
	var parent: Node3D = get_parent() as Node3D
	if parent != null:
		parent.global_position -= shift
