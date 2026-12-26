class_name SceneryTally
extends RefCounted
## What drawn scenery costs as one camera sees it, counted from its nodes: the
## renderer's own counters are not there without a screen.

## The ends of the sun's cascades (sandbox.tscn), m.
const CASCADES: PackedFloat32Array = [15.0, 40.0, 100.0, 250.0]

var draws: int = 0
var triangles: int = 0
var shadow_draws: int = 0
var shadow_triangles: int = 0


## Counts everything of `under` that `camera` sees or that casts a shadow.
func _init(under: Node, camera: Camera3D) -> void:
	var planes: Array[Plane] = camera.get_frustum()
	var eye: Vector3 = camera.global_position
	for node: Node in under.find_children("*", "GeometryInstance3D", true, false):
		var figure: GeometryInstance3D = node
		if not figure.is_visible_in_tree() or _triangles(figure) == 0:
			continue
		var box: AABB = figure.global_transform * _box(figure)
		var away: float = box.get_center().distance_to(eye)
		var to: float = figure.visibility_range_end
		if away < figure.visibility_range_begin or (to > 0.0 and away >= to):
			continue
		if figure.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			_count_shadow(figure, box, eye)
		elif planes.all(func(plane: Plane) -> bool: return not _is_over(plane, box)):
			draws += 1
			triangles += _triangles(figure)


func _to_string() -> String:
	return "%d draws + %d, %dk triangles + %dk" % [
		draws, shadow_draws, triangles / 1000, shadow_triangles / 1000,
	]


## Once for every cascade it may lie in.
func _count_shadow(figure: GeometryInstance3D, box: AABB, eye: Vector3) -> void:
	var nearest: float = eye.distance_to(eye.clamp(box.position, box.end))
	var furthest: float = box.get_center().distance_to(eye) + box.size.length() * 0.5
	var from: float = 0.0
	for to: float in CASCADES:
		if nearest <= to and furthest >= from:
			shadow_draws += 1
			shadow_triangles += _triangles(figure)
		from = to


static func _triangles(figure: GeometryInstance3D) -> int:
	if figure is ScatterSheet:
		return (figure as ScatterSheet).shown() * (figure as ScatterSheet).triangles_each()
	var mesh: Mesh = (figure as MeshInstance3D).mesh if figure is MeshInstance3D else null
	return ScatterSheet.triangles_of(mesh) if mesh != null else 0


static func _box(figure: GeometryInstance3D) -> AABB:
	return figure.custom_aabb if figure.custom_aabb.has_volume() else figure.get_aabb()


## Whether all of `box` lies on the outer side of `plane`.
static func _is_over(plane: Plane, box: AABB) -> bool:
	return plane.distance_to(box.get_support(-plane.normal)) > 0.0
