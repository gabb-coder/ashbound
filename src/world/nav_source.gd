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
