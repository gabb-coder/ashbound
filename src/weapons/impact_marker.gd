class_name ImpactMarker
extends Node3D
## Short-lived burst showing where a shot landed: a bright core that shrinks
## away and a spray of sparks.

@export var lifetime_seconds: float = 0.4
## How long the bright core takes to shrink to nothing.
@export var core_seconds: float = 0.12

@onready var _core: MeshInstance3D = $Mesh


func _ready() -> void:
	get_tree().create_timer(lifetime_seconds).timeout.connect(queue_free)
	create_tween().tween_property(_core, "scale", Vector3.ZERO, core_seconds)
