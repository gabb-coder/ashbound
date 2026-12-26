class_name RopeView
extends MultiMeshInstance3D
## Draws ropes (HangingRope), all of them as one: each is the same ribbon,
## bent and turned to the eye by rope.gdshader. They cast no shadow: one as
## thin as that would be a row of dots.

const PARTS: int = 14
const LOOK: Shader = preload("res://src/world/scenery/lines/rope.gdshader")
const FLOATS: int = 16

static var _ribbon: ArrayMesh
static var _material: ShaderMaterial


func _init() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _mesh()
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = SceneryViewSettings.RENDER_LAYER


## Shows these and no others.
func take(ropes: Array[HangingRope]) -> void:
	visible = not ropes.is_empty()
	if ropes.is_empty():
		return
	var floats: PackedFloat32Array = PackedFloat32Array()
	var box: AABB = AABB(ropes[0].from, Vector3.ZERO)
	for rope: HangingRope in ropes:
		var frame: Transform3D = rope.frame()
		floats.append_array(PackedFloat32Array([
			frame.basis.x.x, frame.basis.y.x, frame.basis.z.x, frame.origin.x,
			frame.basis.x.y, frame.basis.y.y, frame.basis.z.y, frame.origin.y,
			frame.basis.x.z, frame.basis.y.z, frame.basis.z.z, frame.origin.z,
			rope.thick, 0.0, 0.0, 0.0,
		]))
		box = box.expand(rope.from).expand(rope.to).expand(rope.at(0.5))
	multimesh.instance_count = ropes.size()
	multimesh.buffer = floats
	custom_aabb = box.grow(1.0)


## Its corners say how far along they are and to which side: the shader does
## the rest.
static func _mesh() -> ArrayMesh:
	if _ribbon != null:
		return _ribbon
	_material = ShaderMaterial.new()
	_material.shader = LOOK
	var points: PackedVector3Array = PackedVector3Array()
	var places: PackedVector2Array = PackedVector2Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for step: int in PARTS + 1:
		var share: float = float(step) / PARTS
		for side: float in [-1.0, 1.0]:
			points.append(Vector3(share, -4.0 * share * (1.0 - share), 0.0))
			places.append(Vector2(share, side))
			normals.append(Vector3.BACK)
		if step < PARTS:
			var at: int = step * 2
			indices.append_array(PackedInt32Array([at, at + 1, at + 2, at + 1, at + 3, at + 2]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = places
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	_ribbon = ArrayMesh.new()
	_ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _ribbon
