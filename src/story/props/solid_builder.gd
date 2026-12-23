class_name SolidBuilder
extends RefCounted
## Builds flat-sided solids that stand on the ground plan of what they are:
## a sheet, a bar. Hard edges, no texture coordinates: the materials are
## mapped by position.

var _tool: SurfaceTool = SurfaceTool.new()
var _is_empty: bool = true


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


## A solid with the outline `plan` (x and z, m; convex, either way round),
## from height `bottom` to `top`.
func add_prism(plan: PackedVector2Array, bottom: float, top: float) -> void:
	var points: PackedVector2Array = plan.duplicate()
	if Geometry2D.is_polygon_clockwise(points):
		points.reverse()
	var count: int = points.size()
	for index: int in range(1, count - 1):
		_add_face(points[0], points[index], points[index + 1], top, Vector3.UP)
		_add_face(points[0], points[index + 1], points[index], bottom, Vector3.DOWN)
	for index: int in count:
		var from: Vector2 = points[index]
		var to: Vector2 = points[(index + 1) % count]
		var out: Vector2 = -(to - from).orthogonal().normalized()
		var normal: Vector3 = Vector3(-out.x, 0.0, -out.y)
		var a: Vector3 = Vector3(from.x, bottom, from.y)
		var b: Vector3 = Vector3(to.x, bottom, to.y)
		var up: Vector3 = Vector3.UP * (top - bottom)
		for point: Vector3 in [a, b, b + up, a, b + up, a + up]:
			_add(point, normal)
	_is_empty = false


## A straight bar `width` m wide from `from` to `to`.
func add_bar(from: Vector2, to: Vector2, width: float, bottom: float, top: float) -> void:
	var side: Vector2 = (to - from).normalized().orthogonal() * width * 0.5
	add_prism([from - side, to - side, to + side, from + side], bottom, top)


func commit(mesh: ArrayMesh, material: Material) -> void:
	if _is_empty:
		return
	_tool.set_material(material)
	_tool.commit(mesh)


func _add_face(a: Vector2, b: Vector2, c: Vector2, height: float, normal: Vector3) -> void:
	for point: Vector2 in [a, b, c]:
		_add(Vector3(point.x, height, point.y), normal)


func _add(point: Vector3, normal: Vector3) -> void:
	_tool.set_normal(normal)
	_tool.add_vertex(point)
