class_name NavBaker
extends Node
## The ground monsters find their way over, baked on the host from the
## level's collision. The host owns enemy AI, so clients never bake.
##
## The navigation map is this node's own and canonical: the level's faces go
## in at their canonical positions (WorldOrigin.to_world), and every query
## takes and returns canonical points. An origin shift moves the scene but
## not the map, so nothing here follows it, and no region sits under a node
## that moves.
##
## The bake runs on a worker thread and is polled once per physics tick. It
## is never answered by a callback, which errors once its owner is freed. The
## region is given the mesh only once the bake has finished, because giving
## it a mesh that is still being baked crashes. Queries answer nothing until
## ready_for_queries.
##
## The path query is find_path, not get_path: Node already has a get_path().

## Emitted once, when the map's first iteration holding the baked ground is
## in and queries answer.
signal ready_for_queries

## What closest_point answers before the map is ready: no point at all.
const NO_POINT: Vector3 = Vector3.INF

enum Phase {
	## start() not called yet.
	IDLE,
	## Looking for collision faces, once per tick.
	COLLECTING,
	## The bake runs on a worker thread.
	BAKING,
	## The region has its mesh; waiting for the map to take it in.
	SYNCING,
	## Queries answer.
	READY,
	## Nothing to bake: it warned once and does nothing more.
	FAILED,
	## Left the tree, and freed its map and region. Back in the tree, it is
	## IDLE again and can bake afresh.
	STOPPED,
}

@export var settings: NavBakeSettings = preload("res://src/world/default_nav_bake.tres")

var _phase: Phase = Phase.IDLE
var _source_root: Node3D
var _bounds: AABB
var _retries_left: int = 0
var _navigation_mesh: NavigationMesh
var _map: RID
var _region: RID


## Starts baking the collision of every CSG shape under `source_root` (and
## `source_root` itself) that collides on the WORLD layer, less the ground
## under every still body there that stops a monster (a practice drone),
## inside the canonical box `bounds`. Only the first call does anything, until it leaves
## the tree and comes back.
func start(source_root: Node3D, bounds: AABB) -> void:
	if _phase != Phase.IDLE:
		return
	_source_root = source_root
	_bounds = bounds
	_retries_left = settings.max_source_retries
	_phase = Phase.COLLECTING
	_try_bake()


func is_ready() -> bool:
	return _phase == Phase.READY


## The way over the baked ground from one canonical point to another, as
## canonical corners from the start to the end. Empty until ready, and when
## there is no way.
func find_path(from_canonical: Vector3, to_canonical: Vector3) -> PackedVector3Array:
	if not is_ready():
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(_map, from_canonical, to_canonical, true)


## The point of the baked ground nearest a canonical point, canonical.
## NO_POINT until ready.
func closest_point(canonical: Vector3) -> Vector3:
	if not is_ready():
		return NO_POINT
	return NavigationServer3D.map_get_closest_point(_map, canonical)


func _physics_process(_delta: float) -> void:
	match _phase:
		Phase.COLLECTING:
			_try_bake()
		Phase.BAKING:
			_poll_bake()
		Phase.SYNCING:
			_poll_map()


func _enter_tree() -> void:
	if _phase == Phase.STOPPED:
		_phase = Phase.IDLE


func _exit_tree() -> void:
	_phase = Phase.STOPPED
	if _region.is_valid():
		NavigationServer3D.free_rid(_region)
		_region = RID()
	if _map.is_valid():
		NavigationServer3D.free_rid(_map)
		_map = RID()


## Bakes once the source has faces; until then, tries again next tick, up to
## settings.max_source_retries times.
func _try_bake() -> void:
	var source: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	if _collect_faces(source) > 0:
		_collect_standing_bodies(source)
		_navigation_mesh = _new_navigation_mesh()
		NavigationServer3D.bake_from_source_geometry_data_async(_navigation_mesh, source)
		_phase = Phase.BAKING
		return
	if _retries_left > 0:
		_retries_left -= 1
		return
	_phase = Phase.FAILED
	push_warning("No world collision to bake navigation from: monsters cannot find their way")


## Adds each level collider's faces to `source` at its canonical transform,
## and returns how many face corners (three per face) it added.
func _collect_faces(source: NavigationMeshSourceGeometryData3D) -> int:
	if not is_instance_valid(_source_root) or not _source_root.is_inside_tree():
		return 0
	var shapes: Array[Node] = _source_root.find_children("*", "CSGShape3D", true, false)
	shapes.push_front(_source_root)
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
func _collect_standing_bodies(source: NavigationMeshSourceGeometryData3D) -> void:
	for node: Node in _source_root.find_children("*", "StaticBody3D", true, false):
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
func _is_world_collider(csg: CSGShape3D) -> bool:
	return (
		csg != null
		and csg.is_root_shape()
		and csg.use_collision
		and (csg.collision_layer & PhysicsLayers.WORLD) != 0
	)


func _new_navigation_mesh() -> NavigationMesh:
	var mesh: NavigationMesh = NavigationMesh.new()
	mesh.cell_size = settings.cell_size
	mesh.cell_height = settings.cell_height
	mesh.agent_radius = settings.agent_radius
	mesh.agent_height = settings.agent_height
	mesh.agent_max_climb = settings.agent_max_climb
	mesh.agent_max_slope = settings.agent_max_slope
	mesh.filter_baking_aabb = _bounds
	return mesh


## Once the worker thread is done with the mesh, puts it on a new map of its
## own. The map is made only now, so its first iteration already holds it.
func _poll_bake() -> void:
	if NavigationServer3D.is_baking_navigation_mesh(_navigation_mesh):
		return
	_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(_map, settings.cell_size)
	NavigationServer3D.map_set_cell_height(_map, settings.cell_height)
	NavigationServer3D.map_set_active(_map, true)
	_region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(_region, _map)
	NavigationServer3D.region_set_transform(_region, Transform3D.IDENTITY)
	NavigationServer3D.region_set_navigation_mesh(_region, _navigation_mesh)
	_phase = Phase.SYNCING


## A map answers no query before its first iteration.
func _poll_map() -> void:
	if NavigationServer3D.map_get_iteration_id(_map) == 0:
		return
	_phase = Phase.READY
	ready_for_queries.emit()
