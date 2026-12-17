class_name ImpactBurst
extends Node3D
## One burst of debris, dust or sparks thrown off a struck surface. Its
## particle children fire once along its +Y, then it removes itself.

## How long the slowest particle lives, s.
@export var lifetime_seconds: float = 1.2
## Share of each layer's particles to throw (0 to 1): a slower round throws
## less. Set before the burst enters the tree.
var strength: float = 1.0


func _ready() -> void:
	for child: Node in get_children():
		var layer: GPUParticles3D = child as GPUParticles3D
		if layer != null:
			layer.amount_ratio = strength
			layer.restart()
	get_tree().create_timer(lifetime_seconds).timeout.connect(queue_free)
