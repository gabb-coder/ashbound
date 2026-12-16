class_name ImpactMarker
extends Node3D
## Short-lived marker showing where a shot landed.

@export var lifetime_seconds: float = 0.4


func _ready() -> void:
	get_tree().create_timer(lifetime_seconds).timeout.connect(queue_free)
