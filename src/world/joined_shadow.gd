class_name JoinedShadow
extends MeshInstance3D
## The shadow of many things that never move against each other, as one: what
## they are made of is joined into one plain mesh that only casts, and they
## themselves cast no more. A thing in the reach of three of the sun's
## cascades is drawn three times over for its shadow alone, and a house of
## twenty parts sixty times. The shadow is the same to the last triangle.

## Seen by nobody; its faces cast from the same side as those they stand for.
static var _look: StandardMaterial3D


## Has `figures` cast no more, and `mesh` do it for them from now on (see
## joined()). It has to be put into the frame that the mesh is in.
static func instead_of(figures: Array[GeometryInstance3D], mesh: ArrayMesh) -> JoinedShadow:
	for figure: GeometryInstance3D in figures:
		figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shadow: JoinedShadow = JoinedShadow.new()
	shadow.mesh = mesh
	return shadow


## What `figures`, which are all somewhere under `root`, cast in one mesh, in the
## frame of `root`. Null if none of them casts.
static func joined(figures: Array[GeometryInstance3D], root: Node3D) -> ArrayMesh:
	var points: PackedVector3Array = PackedVector3Array()
	for figure: GeometryInstance3D in figures:
		if figure.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var at: Transform3D = figure.transform
		var up: Node3D = figure.get_parent_node_3d()
		while up != null and up != root:
			at = up.transform * at
			up = up.get_parent_node_3d()
		points.append_array(at * _faces_of(figure))
	return _mesh_of(points)


func _init() -> void:
	name = "JoinedShadow"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if _look == null:
		_look = StandardMaterial3D.new()
		_look.albedo_color = Color.GRAY
	material_override = _look


## Three corners for each triangle.
static func _faces_of(figure: GeometryInstance3D) -> PackedVector3Array:
	if figure is MeshInstance3D and figure.mesh != null:
		return figure.mesh.get_faces()
	if figure is CSGBox3D:
		# Its own mesh is made only at the end of the frame it comes in.
		var box: BoxMesh = BoxMesh.new()
		box.size = figure.size
		return box.get_faces()
	push_warning("%s casts a shadow that cannot be joined" % figure.name)
	return PackedVector3Array()


## With each point once: a corner where three faces meet is worked out once.
static func _mesh_of(points: PackedVector3Array) -> ArrayMesh:
	if points.is_empty():
		return null
	var surface: Array = []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = points
	var tool: SurfaceTool = SurfaceTool.new()
	tool.create_from_arrays(surface)
	tool.index()
	return tool.commit()
