class_name NavSource
extends RefCounted
## Gathers what the ground monsters walk on is baked from (NavBaker), and
## makes the empty mesh it is baked into.

## The faces of a box of 1 m, made once: a level has hundreds of boxes.
static var _unit_box: PackedVector3Array = PackedVector3Array()


## Adds the faces of `root` and every CSG shape under it that collides on the
## WORLD layer to `source`, and those of every still body there that does,
## each at its canonical transform, and returns how many face corners (three
## per face) it added.
##
## What the story puts down (StoryLevelLoader) counts only where it is CSG: its
## still bodies are a farm far away, with a map of its own, and lids that
## people carry about.
##
## CSG has its faces only a moment after it enters the tree. With none of it
## ready yet this returns 0, whatever the bodies gave: ask again with a new
## `source`, or the ground itself would be missing.
static func add_level(source: NavigationMeshSourceGeometryData3D, root: Node3D) -> int:
	if not is_instance_valid(root) or not root.is_inside_tree():
		return 0
	var shapes: Array[CSGShape3D] = _world_csg(root)
	var count: int = _add_csg(source, shapes)
	if count == 0 and not shapes.is_empty():
		return 0
	return count + _add_level_bodies(source, root)


## `root` and all under it that is CSG and collides on the WORLD layer.
static func _world_csg(root: Node3D) -> Array[CSGShape3D]:
	var found: Array[CSGShape3D] = []
	for node: Node in [root] + root.find_children("*", "CSGShape3D", true, false):
		if _is_world_collider(node as CSGShape3D):
			found.append(node)
	return found


static func _add_csg(
	source: NavigationMeshSourceGeometryData3D, shapes: Array[CSGShape3D]
) -> int:
	var count: int = 0
	for csg: CSGShape3D in shapes:
		var collision: ConcavePolygonShape3D = csg.bake_collision_shape()
		var faces: PackedVector3Array = (
			collision.get_faces() if collision != null else PackedVector3Array()
		)
		if faces.is_empty():
			continue
		var placed: Transform3D = csg.global_transform
		source.add_faces(faces, Transform3D(placed.basis, WorldOrigin.to_world(placed.origin)))
		count += faces.size()
	return count


static func _add_level_bodies(source: NavigationMeshSourceGeometryData3D, root: Node3D) -> int:
	var count: int = 0
	var loaders: Array[Node] = root.find_children("*", "StoryLevelLoader", true, false)
	for node: Node in root.find_children("*", "StaticBody3D", true, false):
		var body: StaticBody3D = node as StaticBody3D
		if loaders.any(func(loader: Node) -> bool: return loader.is_ancestor_of(body)):
			continue
		var placed: Transform3D = body.global_transform
		placed.origin = WorldOrigin.to_world(placed.origin)
		count += _add_body(source, body, placed)
	return count


## Leaves out of `source` the ground under each StaticBody3D on the
## ENEMY_BODY layer: monsters cannot walk through one, down or standing.
static func add_standing_bodies(
	source: NavigationMeshSourceGeometryData3D, root: Node3D, settings: NavBakeSettings
) -> void:
	for node: Node in root.find_children("*", "StaticBody3D", true, false):
		var body: StaticBody3D = node as StaticBody3D
		if (body.collision_layer & PhysicsLayers.ENEMY_BODY) == 0:
			continue
		for child: Node in body.find_children("*", "CollisionShape3D", false, false):
			var shape: CollisionShape3D = child as CollisionShape3D
			var bounds: AABB = shape.global_transform * shape.shape.get_debug_mesh().get_aabb()
			var at: Vector3 = WorldOrigin.to_world(bounds.position)
			var outline: PackedVector3Array = [
				at, at + Vector3(bounds.size.x, 0.0, 0.0),
				at + Vector3(bounds.size.x, 0.0, bounds.size.z), at + Vector3(0.0, 0.0, bounds.size.z),
			]
			# From a little under it, so the ground it stands on goes too.
			var height: float = bounds.size.y + settings.agent_max_climb
			source.add_projected_obstruction(
				outline, at.y - settings.agent_max_climb, height, false
			)


## Only a CSG tree's root builds collision; its children only shape it.
static func _is_world_collider(csg: CSGShape3D) -> bool:
	return (
		csg != null
		and csg.is_root_shape()
		and csg.use_collision
		and (csg.collision_layer & PhysicsLayers.WORLD) != 0
	)


## An empty mesh that bakes with `settings` inside the box `bounds`.
static func new_mesh(settings: NavBakeSettings, bounds: AABB) -> NavigationMesh:
	var mesh: NavigationMesh = NavigationMesh.new()
	mesh.cell_size = settings.cell_size
	mesh.cell_height = settings.cell_height
	mesh.agent_radius = settings.agent_radius
	mesh.agent_height = settings.agent_height
	mesh.agent_max_climb = settings.agent_max_climb
	mesh.agent_max_slope = settings.agent_max_slope
	mesh.filter_baking_aabb = bounds
	return mesh


## Adds the land in the square `half` m each way from `middle` (canonical; x
## and z whole metres) to `source`, as the triangles it collides with, moved
## so that `middle` is its (0, 0, 0). Returns how many corners it added.
static func add_land(
	source: NavigationMeshSourceGeometryData3D, land: TerrainGenerator, middle: Vector3, half: int
) -> int:
	var side: int = 2 * half + 1
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(side * side)
	for index: int in heights.size():
		heights[index] = land.height_at(
			middle.x - half + index % side, middle.z - half + floori(float(index) / side)
		) - middle.y
	var faces: PackedVector3Array = PackedVector3Array()
	for row: int in side - 1:
		for column: int in side - 1:
			var at: int = row * side + column
			var corner: Vector2 = Vector2(column - half, row - half)
			var north_west: Vector3 = Vector3(corner.x, heights[at], corner.y)
			var north_east: Vector3 = Vector3(corner.x + 1.0, heights[at + 1], corner.y)
			var south_west: Vector3 = Vector3(corner.x, heights[at + side], corner.y + 1.0)
			var south_east: Vector3 = Vector3(
				corner.x + 1.0, heights[at + side + 1], corner.y + 1.0
			)
			faces.append_array([north_west, north_east, south_west])
			faces.append_array([north_east, south_east, south_west])
	source.add_faces(faces, Transform3D.IDENTITY)
	return faces.size()


## Adds the shapes of every still body under `root` that collides on the WORLD
## layer to `source`, placed as they are in `root`'s own space. Returns how
## many corners it added. Boxes, cylinders and triangles only.
static func add_solids(source: NavigationMeshSourceGeometryData3D, root: Node3D) -> int:
	var count: int = 0
	for node: Node in root.find_children("*", "StaticBody3D", true, false):
		var body: StaticBody3D = node as StaticBody3D
		count += _add_body(source, body, _place_in(root, body))
	return count


## Adds the shapes of `body`, which stands at `placed`, if it collides on the
## WORLD layer: those of its CollisionShape3Ds and those it was given in code
## (SceneryBodies) alike.
static func _add_body(
	source: NavigationMeshSourceGeometryData3D, body: StaticBody3D, placed: Transform3D
) -> int:
	if (body.collision_layer & PhysicsLayers.WORLD) == 0:
		return 0
	var count: int = 0
	for holder: int in body.get_shape_owners():
		if body.is_shape_owner_disabled(holder):
			continue
		var place: Transform3D = placed * body.shape_owner_get_transform(holder)
		for index: int in body.shape_owner_get_shape_count(holder):
			var shape: Shape3D = body.shape_owner_get_shape(holder, index)
			var faces: PackedVector3Array = _faces_of(shape)
			if faces.is_empty():
				push_warning("%s is left out of the walking map: %s" % [body.name, shape])
				continue
			source.add_faces(faces, place)
			count += faces.size()
	return count


## A number that stands for what is in `source`, the same on every machine:
## heights and places to the centimetre.
static func hash_of(source: NavigationMeshSourceGeometryData3D) -> int:
	var rounded: PackedInt32Array = PackedInt32Array()
	for number: float in source.get_vertices():
		rounded.append(roundi(number * 100.0))
	return hash(rounded)


static func _faces_of(shape: Shape3D) -> PackedVector3Array:
	if shape is BoxShape3D:
		if _unit_box.is_empty():
			_unit_box = BoxMesh.new().get_faces()
		return Transform3D(Basis.from_scale((shape as BoxShape3D).size), Vector3.ZERO) * _unit_box
	if shape is CylinderShape3D:
		var cylinder: CylinderMesh = CylinderMesh.new()
		cylinder.height = (shape as CylinderShape3D).height
		cylinder.top_radius = (shape as CylinderShape3D).radius
		cylinder.bottom_radius = cylinder.top_radius
		cylinder.radial_segments = 16
		return cylinder.get_faces()
	if shape is ConcavePolygonShape3D:
		return (shape as ConcavePolygonShape3D).get_faces()
	return PackedVector3Array()


## Where `node` is in `root`'s space, whether or not they are in the tree.
static func _place_in(root: Node3D, node: Node3D) -> Transform3D:
	var place: Transform3D = Transform3D.IDENTITY
	var at: Node3D = node
	while at != root and at != null:
		place = at.transform * place
		at = at.get_parent() as Node3D
	return place
