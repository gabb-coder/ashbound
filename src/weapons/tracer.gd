class_name Tracer
extends Node3D
## Short-lived glowing streak along the path of a shot, thinning out as it
## fades. Purely cosmetic.

## Above this much vertical aim, "up" cannot be used to orient the streak.
const VERTICAL_LIMIT: float = 0.99

@export var lifetime_seconds: float = 0.09
@export var thickness: float = 0.022
## Paths shorter than this are not drawn.
@export var minimum_length: float = 0.05

var _length: float = 0.0

@onready var _mesh: MeshInstance3D = $Mesh


func _ready() -> void:
	get_tree().create_timer(lifetime_seconds).timeout.connect(queue_free)


## Lays the streak between two points in local (scene) space. Call once the
## tracer is in the tree.
func stretch(from: Vector3, to: Vector3) -> void:
	var along: Vector3 = to - from
	_length = along.length()
	visible = _length >= minimum_length
	if not visible:
		return
	var direction: Vector3 = along / _length
	var up: Vector3 = Vector3.RIGHT if absf(direction.y) > VERTICAL_LIMIT else Vector3.UP
	global_transform = Transform3D(Basis.looking_at(direction, up), from + along / 2.0)
	_mesh.scale = Vector3(thickness, thickness, _length)
	create_tween().tween_property(
		_mesh, "scale", Vector3(0.0, 0.0, _length), lifetime_seconds
	)


func get_length() -> float:
	return _length
