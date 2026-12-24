class_name ChunkManager
extends Node3D
## Keeps solid ground round the players, made from GameState.ground_seed as
## they travel. The host keeps it round everyone in the session and every
## monster, since it moves or judges them all; a client only round its own
## player (GroundUsers). Ground no chunk covers is still there for rays:
## WorldRay works it out (FarGround), with this node as what was struck.
##
## New ground is made a little each frame, the nearest first. The block round
## a player reaches at least 64 m ahead of them, about nine seconds at a
## sprint, so it is there long before they are. Whoever moves a player some
## other way asks for the ground first (require).
##
## Stands at the canonical origin: the places of its chunks are canonical.
## The pad's ground is part of the level and never a chunk.

## Runs ahead of the players in a physics tick, so that they never step onto
## ground that is about to be made.
const TICK_PRIORITY: int = -10
## A body placed at a point touches ground up to this far from it, m.
const BODY_REACH: float = 1.0

## The one in the tree, or null in a scene without streamed ground.
static var active: ChunkManager = null

@export var terrain: TerrainSettings = preload("res://src/world/default_terrain.tres")
@export var streaming: GroundStreaming = preload("res://src/world/default_ground_streaming.tres")
## The levelled places of the story's world.
@export var story_sites: SiteLayout = preload("res://src/world/sites/story_sites.tres")

var generator: TerrainGenerator
## Whether something hides the world from the player just now. Ground is then
## made much faster, at the cost of the frame rate.
var is_covered: bool = false
## When work on new ground is to stop in this frame, on Time.get_ticks_usec().
## Collision comes first; ground that is only drawn takes what is left.
var frame_deadline: int = 0
## Times this peer's own player reached ground that was not ready, and had to
## wait for it. Anything but 0 is a fault in the streaming.
var late_builds: int = 0

var _chunks: Dictionary[Vector2i, TerrainChunk] = {}
## Chunks still to be made, the next one first.
var _missing: Array[Vector2i] = []
## The chunk being made, and its heights so far; null when none is.
var _job: HeightJob
var _job_coord: Vector2i
## The chunk everyone it is kept for was in when `_missing` was last worked out.
var _seen_in: Array[Vector2i] = []


func _init() -> void:
	process_physics_priority = TICK_PRIORITY
	add_child(OriginShiftFollower.new())


func _enter_tree() -> void:
	active = self
	global_position = WorldOrigin.to_local(Vector3.ZERO)
	EventBus.ground_seed_changed.connect(_fit_ground)
	EventBus.world_kind_changed.connect(_on_world_kind_changed)
	if generator != null:
		_stand_in_for_missing_ground()
	_fit_ground(GameState.ground_seed)


func _exit_tree() -> void:
	EventBus.ground_seed_changed.disconnect(_fit_ground)
	EventBus.world_kind_changed.disconnect(_on_world_kind_changed)
	if active == self:
		active = null
		WorldRay.far_ground = null


func _physics_process(_delta: float) -> void:
	_follow_users()
	var own: Vector3 = GroundUsers.own_position(terrain)
	if own.is_finite() and not _is_solid(TerrainSettings.chunk_at(own.x, own.z)):
		late_builds += 1
		require(own)


func _process(delta: float) -> void:
	frame_deadline = Time.get_ticks_usec() + streaming.budget_usec(is_covered, delta)
	while _step_missing() and Time.get_ticks_usec() < frame_deadline:
		pass


## Makes sure there is ground to stand on at `world_position` (canonical) and
## all round a body there, at once. For a player about to be put there.
func require(world_position: Vector3) -> void:
	for coord: Vector2i in _missing_under(world_position):
		var job: HeightJob = _job if _is_making(coord) else TerrainChunk.plan(generator, coord)
		job.finish()
		_add_chunk(coord, job)


## Whether there is ground for a body at `world_position` (canonical). If not
## it is made after what is being made already, as time allows: ask again
## until it is there, and use it then, for nothing keeps it. For whatever can
## wait, where require() would hold a frame up.
func ask_for(world_position: Vector3) -> bool:
	var coords: Array[Vector2i] = _missing_under(world_position)
	for coord: Vector2i in coords:
		if not _is_making(coord) and not _missing.has(coord):
			_missing.append(coord)
	return coords.is_empty()


## The chunks a body at `world_position` would touch that are not solid.
func _missing_under(world_position: Vector3) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	if not GroundUsers.is_in_world(world_position, terrain):
		return found
	var at: Vector2 = Vector2(world_position.x, world_position.z)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var near: Vector2 = at + corner * BODY_REACH
		var coord: Vector2i = TerrainSettings.chunk_at(near.x, near.y)
		if not _is_solid(coord) and not found.has(coord):
			found.append(coord)
	return found


## Whether all the ground kept round a player at `world_position` (canonical)
## is there.
func is_ready_round(world_position: Vector3) -> bool:
	var round_it: PackedVector3Array = [world_position]
	return ChunkRing.wanted(round_it, streaming.load_ring, terrain).all(has_chunk)


## Whether chunk `coord` is solid here now. Never the case for the pad's.
func has_chunk(coord: Vector2i) -> bool:
	return _chunks.has(coord)


func chunk_count() -> int:
	return _chunks.size()


## Height of the ground at `world_position` (canonical), loaded or not, m.
## Knows nothing of what stands on it.
func ground_height(world_position: Vector3) -> float:
	return generator.ground_height(world_position.x, world_position.z)


## Which way the ground faces at `world_position` (canonical).
func ground_normal(world_position: Vector3) -> Vector3:
	return generator.ground_normal(world_position.x, world_position.z)


## What unloaded ground is made of where it faces `normal` (a unit vector).
func surface_at(normal: Vector3) -> SurfaceMaterial:
	return generator.surface_for(normal)


## Works out what is missing and lets go of what nobody is near any more,
## whenever anyone it is kept for has entered another chunk.
func _follow_users() -> void:
	var users: PackedVector3Array = GroundUsers.positions(terrain)
	var seen_in: Array[Vector2i] = []
	for user: Vector3 in users:
		seen_in.append(TerrainSettings.chunk_at(user.x, user.z))
	# While a session starts or ends this peer has no player for a moment;
	# the ground waits for it.
	if users.is_empty() or seen_in == _seen_in:
		return
	_seen_in = seen_in
	_missing = ChunkRing.wanted(users, streaming.load_ring, terrain).filter(
		func(coord: Vector2i) -> bool: return not has_chunk(coord)
	)
	if _job != null and not _missing.has(_job_coord):
		_job = null
	for coord: Vector2i in _chunks.keys():
		if not ChunkRing.keeps(coord, users, streaming.unload_ring):
			_drop_chunk(coord)


## Does one small piece of the work. Returns whether there is more.
func _step_missing() -> bool:
	if _job == null:
		while not _missing.is_empty() and has_chunk(_missing[0]):
			_missing.pop_front()
		if _missing.is_empty():
			return false
		_job_coord = _missing.pop_front()
		_job = TerrainChunk.plan(generator, _job_coord)
	if _job.step(streaming.rows_per_step):
		_add_chunk(_job_coord, _job)
	return true


func _add_chunk(coord: Vector2i, heights: HeightJob) -> void:
	if _is_making(coord):
		_job = null
	var chunk: TerrainChunk = TerrainChunk.new(generator, coord, heights.get_heights())
	_chunks[coord] = chunk
	add_child(chunk)
	EventBus.chunk_loaded.emit(coord)


## Its body leaves the world at once, not at the end of the frame.
func _drop_chunk(coord: Vector2i) -> void:
	var chunk: TerrainChunk = _chunks[coord]
	_chunks.erase(coord)
	remove_child(chunk)
	chunk.queue_free()
	EventBus.chunk_unloaded.emit(coord)


func _is_making(coord: Vector2i) -> bool:
	return _job != null and _job_coord == coord


func _is_solid(coord: Vector2i) -> bool:
	return has_chunk(coord) or terrain.is_pad(coord)


func _stand_in_for_missing_ground() -> void:
	WorldRay.far_ground = FarGround.new(generator, self, has_chunk)


func _on_world_kind_changed(_kind: int) -> void:
	_fit_ground(GameState.ground_seed)


## The levelled places there are now in the world of `ground_seed`, or null:
## only the story has any, and only in the world they were fitted to.
func _layout_of(ground_seed: int) -> SiteLayout:
	var is_story: bool = GameState.world_kind == GameState.WorldKind.STORY
	if is_story and story_sites != null and story_sites.world_seed == ground_seed:
		return story_sites
	return null


## The ground is to be that of `ground_seed` and what is played now. If that
## makes it another world all the ground goes, and what this peer's player
## stands on is made anew at once.
func _fit_ground(ground_seed: int) -> void:
	var layout: SiteLayout = _layout_of(ground_seed)
	if (
		generator != null and generator.ground_seed == ground_seed and generator.layout == layout
	):
		return
	generator = TerrainGenerator.new(terrain, ground_seed, layout)
	_stand_in_for_missing_ground()
	_job = null
	_missing.clear()
	_seen_in.clear()
	for coord: Vector2i in _chunks.keys():
		_drop_chunk(coord)
	require(GroundUsers.own_position(terrain))
