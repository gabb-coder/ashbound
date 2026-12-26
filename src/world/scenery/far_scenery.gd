class_name FarScenery
extends RefCounted
## The solid scenery this peer has no bodies for: what stands in chunks it has
## not loaded. A ray that leaves the loaded chunks asks here, so a wall far
## from every player stops a round on every peer alike.
##
## The boxes stand in a physics space of their own that never runs, where the
## engine answers rays by the very rules it has in the world: in canonical
## coordinates, so that no origin shift concerns them. A chunk's are put there
## when the first ray crosses it.

## So many chunks are kept at least, and never more than twice as many.
const REMEMBERED: int = 256
## Where a ray crosses a chunk its height over the ground is looked at this
## often, m. The ground may be so much higher beside it, m, where something
## stands that reaches out to it.
const LOOK_SPACING: float = 12.0
const LOOK_MARGIN: float = 8.0
const CARRIER_NAME: String = "Far_%s"

## Told a chunk (Vector2i), hands over the work of planning it that somebody has
## begun ahead of time (SceneryJob), or null.
var begun: Callable = Callable()
## Pieces of planning that had to be done while a ray was waiting, since nobody
## had been there before it.
var late_pieces: int = 0

var _plan: SceneryPlan
## Carries what a ray that meets this scenery reports as its collider.
var _holder: Node3D
## Tells whether a chunk (Vector2i) has its bodies here now.
var _has_chunk: Callable
var _space: RID
## Of each chunk that is in the space, its bodies and their shapes.
var _made: Dictionary[Vector2i, Array] = {}
## Those kept longer, let go of all at once when there are enough new.
var _older: Dictionary[Vector2i, Array] = {}
var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


func _init(plan: SceneryPlan, holder: Node3D, has_chunk: Callable) -> void:
	_plan = plan
	_holder = holder
	_has_chunk = has_chunk
	_space = PhysicsServer3D.space_create()
	_query.collision_mask = PhysicsLayers.WORLD


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Too late to call a method of its own.
		FarScenery._free_all(_made)
		FarScenery._free_all(_older)
		PhysicsServer3D.free_rid(_space)


## What the line from `from` to `to` (canonical) meets first of the scenery
## that is not loaded, as PhysicsDirectSpaceState3D.intersect_ray tells it, its
## position in local space: empty for nothing.
func cast(from: Vector3, to: Vector3) -> Dictionary:
	if not _bring_in(from, to):
		return {}
	_query.from = from
	_query.to = to
	var hit: Dictionary = PhysicsServer3D.space_get_direct_state(_space).intersect_ray(_query)
	if hit.is_empty():
		return {}
	hit["position"] = WorldOrigin.to_local(hit["position"])
	# Nobody finds a body of the world by these.
	hit["rid"] = RID()
	hit["shape"] = 0
	hit["face_index"] = -1
	return hit


## Lets go of everything it has made.
func forget() -> void:
	_free_all(_made)
	_free_all(_older)


## How many chunks are in the space.
func count() -> int:
	return _made.size() + _older.size()


## The chunks the line from `from` to `to` (canonical) crosses, in that order,
## that it could meet anything in and nobody has planned yet.
func unknown_on(from: Vector3, to: Vector3) -> Array[Vector2i]:
	return _crossed(from, to, true)


## Puts the scenery of the chunks into the space that the line crosses and
## that are not loaded. Returns whether it could meet any.
func _bring_in(from: Vector3, to: Vector3) -> bool:
	var could_meet: bool = false
	for coord: Vector2i in _crossed(from, to):
		could_meet = _has_solids(coord) or could_meet
	return could_meet


## The chunks that are not loaded and that the line crosses low enough to meet
## something; only the unplanned ones of them if `only_unknown`.
func _crossed(from: Vector3, to: Vector3, only_unknown: bool = false) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var way: Vector3 = to - from
	var coord: Vector2i = TerrainSettings.chunk_at(from.x, from.z)
	var at: float = 0.0
	while at < 1.0:
		var out_x: float = _leaves_at(from.x, way.x, coord.x)
		var out_z: float = _leaves_at(from.z, way.z, coord.y)
		var out: float = maxf(at, minf(minf(out_x, out_z), 1.0))
		if (
			not (only_unknown and _plan.has_cell(coord)) and _is_missing(coord)
			and _is_low(from + way * at, from + way * out)
		):
			found.append(coord)
		at = out
		if out_x <= out_z:
			coord.x += 1 if way.x > 0.0 else -1
		else:
			coord.y += 1 if way.z > 0.0 else -1
	return found


func _is_missing(coord: Vector2i) -> bool:
	return not _plan.is_bare(coord) and not _has_chunk.call(coord)


## Whether anything can be as high as the line from `from` to `to`, all in one
## chunk: what is shot over the hills need not know what stands on them.
func _is_low(from: Vector3, to: Vector3) -> bool:
	var across: float = Vector2(to.x - from.x, to.z - from.z).length()
	var looks: int = ceili(across / LOOK_SPACING) + 1
	for look: int in looks + 1:
		var point: Vector3 = from.lerp(to, float(look) / looks)
		var over: float = point.y - _plan.ground.height_at(point.x, point.z)
		if over < _plan.rules.highest + LOOK_MARGIN:
			return true
	return false


## Whether chunk `coord` has anything solid; it is in the space from then on.
func _has_solids(coord: Vector2i) -> bool:
	if _made.has(coord):
		return not _made[coord].is_empty()
	if _made.size() >= REMEMBERED:
		_free_all(_older)
		_older = _made
		_made = {}
	if _older.has(coord):
		_made[coord] = _older[coord]
		_older.erase(coord)
	else:
		_made[coord] = _make(_cell_now(coord))
	return not _made[coord].is_empty()


## The scenery of chunk `coord`, whatever is still to be done for that.
func _cell_now(coord: Vector2i) -> SceneryCell:
	if _plan.has_cell(coord):
		return _plan.cell(coord)
	var job: SceneryJob = begun.call(coord) if begun.is_valid() else null
	if job == null:
		job = _plan.plan_cell(coord)
	late_pieces += 1
	while not job.step():
		late_pieces += 1
	return job.get_cell()


func _make(cell: SceneryCell) -> Array[RID]:
	var made: Array[RID] = []
	var bodies: Dictionary[SurfaceMaterial, RID] = {}
	for index: int in cell.boxes.size():
		var surface: SurfaceMaterial = cell.surfaces[index]
		if not bodies.has(surface):
			bodies[surface] = _new_body(surface)
			made.append(bodies[surface])
		var shape: RID = PhysicsServer3D.box_shape_create()
		PhysicsServer3D.shape_set_data(shape, cell.halves[index])
		PhysicsServer3D.body_add_shape(bodies[surface], shape, cell.boxes[index])
		made.append(shape)
	# Only now, so that it is taken up once and not again for every box.
	for body: RID in bodies.values():
		PhysicsServer3D.body_set_space(body, _space)
	return made


func _new_body(surface: SurfaceMaterial) -> RID:
	var body: RID = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(body, PhysicsLayers.WORLD)
	PhysicsServer3D.body_set_collision_mask(body, 0)
	PhysicsServer3D.body_attach_object_instance_id(body, _carrier(surface).get_instance_id())
	return body


## The node that stands for all far scenery made of `surface`: whoever is told
## of a hit asks it for the surface, and leaves marks on it.
func _carrier(surface: SurfaceMaterial) -> Node3D:
	var called: String = CARRIER_NAME % surface.id
	var carrier: Node3D = _holder.get_node_or_null(called)
	if carrier == null:
		carrier = Node3D.new()
		carrier.name = called
		carrier.set_meta(SurfaceMaterial.META_KEY, surface)
		_holder.add_child(carrier)
	return carrier


static func _free_all(kept: Dictionary[Vector2i, Array]) -> void:
	for made: Array in kept.values():
		for rid: RID in made:
			PhysicsServer3D.free_rid(rid)
	kept.clear()


## The share of its way at which a line that starts at `from` and goes `way`
## along one axis leaves chunk `index` of that axis; INF if it never does.
static func _leaves_at(from: float, way: float, index: int) -> float:
	if way == 0.0:
		return INF
	return ((index + 1 if way > 0.0 else index) * TerrainSettings.CHUNK_SIZE - from) / way
