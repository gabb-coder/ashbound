class_name MonsterHitboxes
extends Node3D
## Holds a monster's five hitboxes, named and ordered as MonsterPose's slots
## (Throat, Head, Chest, Belly, Haunch), each with a CollisionShape3D child
## "Shape" holding a sphere of its own (local to the scene, so resizing one
## monster's throat leaves every other's alone). It sits at the root's
## origin, unturned, so the hitboxes' positions are root-local, as
## MonsterPose gives them. Only pose() moves them, so the host's history and
## every client's copy agree on where they are.

var _hitboxes: Array[Hitbox] = []
var _shapes: Array[SphereShape3D] = []
var _centres: PackedVector3Array = PackedVector3Array()
var _radii: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	for slot_name: String in MonsterPose.NAMES:
		var hitbox: Hitbox = get_node(slot_name)
		_hitboxes.append(hitbox)
		_shapes.append((hitbox.get_node(^"Shape") as CollisionShape3D).shape as SphereShape3D)


## The hitbox in MonsterPose slot `slot`.
func get_hitbox(slot: int) -> Hitbox:
	return _hitboxes[slot]


## Places and sizes every hitbox where MonsterPose has it `state_time` s into
## `state` (a MonsterStateId.Id) with that state's `aux` and `param`, the head
## turned `head_yaw` radians from straight ahead.
func pose(
	archetype: MonsterArchetype, state: int, state_time: float, aux: int, param: Vector3,
	head_yaw: float
) -> void:
	MonsterPose.apply(archetype, state, state_time, aux, param, head_yaw, _centres, _radii)
	for slot: int in MonsterPose.COUNT:
		_hitboxes[slot].position = _centres[slot]
		if _hitboxes[slot].radius != _radii[slot]:
			_hitboxes[slot].radius = _radii[slot]
			_shapes[slot].radius = _radii[slot]


## Lets rounds strike every hitbox, or pass through them all.
func set_enabled(enabled: bool) -> void:
	for hitbox: Hitbox in _hitboxes:
		hitbox.set_enabled(enabled)
