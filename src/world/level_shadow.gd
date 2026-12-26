class_name LevelShadow
extends Node3D
## Casts the shadows of the level's own blocks as one (JoinedShadow). Stands
## where the level's root does. What casts nothing any more, because something
## else is drawn over it, is left out.

## They never move, nor are they ever hidden.
@export var blocks: Array[GeometryInstance3D] = []


func _ready() -> void:
	var mesh: ArrayMesh = JoinedShadow.joined(blocks, get_parent_node_3d())
	if mesh != null:
		add_child(JoinedShadow.instead_of(blocks, mesh))
