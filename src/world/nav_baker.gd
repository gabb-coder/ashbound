class_name NavBaker
extends Node
## The ground monsters find their way over, baked on the host from the
## level's collision, or baked beforehand (start_prepared). The host owns
## enemy AI, so clients never bake. Each NavBaker has a map to itself, so any
## number of them can be there side by side and none sees another's ground.
##
## The navigation map is this node's own and canonical: the level's faces go
## in at their canonical positions (WorldOrigin.to_world), and every query
## takes and returns canonical points. An origin shift moves the scene but
## not the map, so nothing here follows it, and no region sits under a node
## that moves.
##
## The bake runs on a worker thread and is polled once per physics tick, and so
## does the cleaning after it (NavClean): of what was baked only the one piece
## of ground that hangs together stays, not the roofs, the tops of walls and
## the insides of things, where nobody could follow or get away. It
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
	## What nobody can get to is taken out, on a worker thread too.
	CLEANING,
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
## The WorkerThreadPool's number for the cleaning, while that runs.
var _cleaning: int = -1
var _map: RID
var _region: RID


## Starts baking the collision of every CSG shape under `source_root` (and
## `source_root` itself) and of every still body there that collides on the
## WORLD layer (NavSource.add_level), less the ground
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


## Takes the ground of `prepared`, baked beforehand, in place of baking: it
## is ready within a few physics ticks. Like start(), only the first call
## does anything.
func start_prepared(prepared: SiteNav) -> void:
	if _phase != Phase.IDLE:
		return
	if prepared == null or prepared.mesh == null or prepared.mesh.get_polygon_count() == 0:
		_phase = Phase.FAILED
		push_warning("There is no ground in the prepared map: monsters cannot find their way")
		return
	_navigation_mesh = prepared.mesh
	_make_map(prepared.origin)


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
		Phase.CLEANING:
			_poll_cleaning()
		Phase.SYNCING:
			_poll_map()


func _enter_tree() -> void:
	if _phase == Phase.STOPPED:
		_phase = Phase.IDLE


func _exit_tree() -> void:
	_phase = Phase.STOPPED
	if _cleaning >= 0:
		# Milliseconds; and whoever starts a task has to see it out.
		WorkerThreadPool.wait_for_task_completion(_cleaning)
		_cleaning = -1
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
	if NavSource.add_level(source, _source_root) > 0:
		NavSource.add_standing_bodies(source, _source_root, settings)
		_navigation_mesh = NavSource.new_mesh(settings, _bounds)
		NavigationServer3D.bake_from_source_geometry_data_async(_navigation_mesh, source)
		_phase = Phase.BAKING
		return
	if _retries_left > 0:
		_retries_left -= 1
		return
	_phase = Phase.FAILED
	push_warning("No world collision to bake navigation from: monsters cannot find their way")


## Once the worker thread is done with the mesh, has it cleaned on another.
func _poll_bake() -> void:
	if NavigationServer3D.is_baking_navigation_mesh(_navigation_mesh):
		return
	_cleaning = WorkerThreadPool.add_task(NavClean.clean.bind(_navigation_mesh))
	_phase = Phase.CLEANING


## Puts the cleaned mesh on a new map of its own. The map is made only now, so
## its first iteration already holds it.
func _poll_cleaning() -> void:
	if not WorkerThreadPool.is_task_completed(_cleaning):
		return
	WorkerThreadPool.wait_for_task_completion(_cleaning)
	_cleaning = -1
	_make_map(Vector3.ZERO)


## Puts the mesh, whose own (0, 0, 0) is at `origin` (canonical), on a map.
func _make_map(origin: Vector3) -> void:
	_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(_map, settings.cell_size)
	NavigationServer3D.map_set_cell_height(_map, settings.cell_height)
	NavigationServer3D.map_set_active(_map, true)
	_region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(_region, _map)
	NavigationServer3D.region_set_transform(_region, Transform3D(Basis.IDENTITY, origin))
	NavigationServer3D.region_set_navigation_mesh(_region, _navigation_mesh)
	_phase = Phase.SYNCING


## A map answers no query before its first iteration.
func _poll_map() -> void:
	if NavigationServer3D.map_get_iteration_id(_map) == 0:
		return
	_phase = Phase.READY
	ready_for_queries.emit()
