class_name NavSource
extends RefCounted
## Gathers what the ground monsters walk on is baked from (NavBaker), and
## makes the empty mesh it is baked into.


## Adds the faces of `root` and every CSG shape under it that collides on the
## WORLD layer to `source`, each at its canonical transform, and returns
## how many face corners (three per face) it added.
static func add_level(source: NavigationMeshSourceGeometryData3D, root: Node3D) -> int:
	if not is_instance_valid(root) or not root.is_inside_tree():
		return 0
	var shapes: Array[Node] = root.find_children("*", "CSGShape3D", true, false)
	shapes.push_front(root)
	var count: int = 0
	for node: Node in shapes:
		var csg: CSGShape3D = node as CSGShape3D
		if not _is_world_collider(csg):
			continue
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
	for node: Node in root.find_children("*", "CollisionShape3D", true, false):
		var shape: CollisionShape3D = node as CollisionShape3D
		var body: StaticBody3D = shape.get_parent() as StaticBody3D
		if body == null or shape.disabled or (body.collision_layer & PhysicsLayers.WORLD) == 0:
			continue
		var faces: PackedVector3Array = _faces_of(shape.shape)
		if faces.is_empty():
			push_warning("%s is left out of the walking map: %s" % [shape.name, shape.shape])
			continue
		source.add_faces(faces, _place_in(root, shape))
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
		var box: BoxMesh = BoxMesh.new()
		box.size = (shape as BoxShape3D).size
		return box.get_faces()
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
