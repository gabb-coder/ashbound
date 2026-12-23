class_name ClayRing
extends MultiMeshInstance3D
## The clay packed round the edge of a lid: a ring of clods laid one after
## another. Where each lies depends only on which vent this is, so every
## peer sees the same ring.

## How many clods close the ring.
@export var clods: int = 40
## Half a clod's length, m, least and most, and how much of that is its
## height.
@export var least_size: float = 0.1
@export var most_size: float = 0.18
@export var flatness: float = 0.5
## How far a clod may lie in or out of the lid's edge, m.
@export var stray: float = 0.05
## Tells one vent's ring from another's.
@export var ring_seed: int = 1

var _shown: int = 0


func _ready() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = ring_seed
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = ClodMesh.shared()
	multimesh.instance_count = clods
	multimesh.visible_instance_count = 0
	var edge: PackedVector2Array = LidMesh.outline()
	for index: int in clods:
		multimesh.set_instance_transform(index, _clod_at(edge, float(index) / clods, rng))


## Lays the first `share` (0 to 1) of the ring.
func show_share(share: float) -> void:
	_shown = clods if share >= 1.0 else floori(share * clods)
	if multimesh.visible_instance_count != _shown:
		multimesh.visible_instance_count = _shown


func get_shown() -> int:
	return _shown


## Where clod `index` lies, in local space.
func get_clod_position(index: int) -> Vector3:
	return global_transform * multimesh.get_instance_transform(index).origin


func _clod_at(edge: PackedVector2Array, along: float, rng: RandomNumberGenerator) -> Transform3D:
	var at: Vector2 = _point_along(edge, along)
	var out: Vector2 = at.normalized()
	at += out * rng.randf_range(-stray, stray)
	var size: float = rng.randf_range(least_size, most_size)
	var length: float = size * rng.randf_range(1.0, 1.6)
	var turn: Basis = Basis(Vector3.UP, atan2(out.x, out.y) + rng.randf_range(-0.6, 0.6))
	turn *= Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
	# Half of them are the same clod turned round.
	if rng.randf() < 0.5:
		turn *= Basis(Vector3.UP, PI)
	var shape: Basis = turn * Basis.from_scale(Vector3(length, size * flatness, size))
	return Transform3D(shape, Vector3(at.x, 0.012, at.y))


## The point `along` (0 to 1) the way round the closed line `edge`.
static func _point_along(edge: PackedVector2Array, along: float) -> Vector2:
	var round_it: float = 0.0
	for index: int in edge.size():
		round_it += edge[index].distance_to(edge[(index + 1) % edge.size()])
	var left: float = along * round_it
	for index: int in edge.size():
		var from: Vector2 = edge[index]
		var to: Vector2 = edge[(index + 1) % edge.size()]
		var length: float = from.distance_to(to)
		if left <= length:
			return from.lerp(to, left / length)
		left -= length
	return edge[0]
