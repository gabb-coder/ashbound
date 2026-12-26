class_name TerrainView
extends Node3D
## Draws the ground out to where the haze hides it, on every peer, for its own
## camera. What is solid is the ChunkManager's business; both make the same
## ground from its generator. Needs a ChunkManager in the scene, and its place
## in the tree is right after it: they share the frame's time for new ground,
## which runs out while anything in between works.
##
## Tiles are made a little each frame, the nearest first, and a new one is
## drawn only once all those that take over with it are there. They are no
## nodes: all that the camera may see are one draw (GroundSheet), but for those
## with worn ways, which are drawn one by one. What keeps the sun off is drawn
## apart (GroundShade).
##
## Does nothing where nothing is drawn (headless).
##
## Stands at the canonical origin, like the ChunkManager.

const HEADLESS: String = "headless"
const EYE: StringName = &"terrain_eye"
const PAD: StringName = &"pad"
const PAD_CLEARANCE: StringName = &"pad_clearance"
const HEIGHT_MAPS: StringName = &"height_maps"
const HEIGHTS_SIDE: StringName = &"heights_side"
const EDGE_HEIGHTS: StringName = &"edge_heights"
const MORPH_SPACINGS: StringName = &"morph_spacings"
const SKIRT_SPACINGS: StringName = &"skirt_spacings"
const ROCK_FACING: StringName = &"rock_facing"
const LEVELLED_PLACES: StringName = &"levelled_places"
const LEVELLED_REACH: StringName = &"levelled_reach"
const LEVELLED_COUNT: StringName = &"levelled_count"
const CRACK_CELL: StringName = &"crack_cell_m"
## The crack lattices a free world may have, by its ground's seed, whole m; the
## story's world has the one its places were laid out on.
const FREE_CRACK_CELLS: Array[float] = [3.0, 4.0, 5.0]
const STORY_CRACK_CELL: float = 4.0
## The level's own ground, which is worn by the same ways.
const LEVEL_GROUND: StringName = &"arena_ground"
## As many levelled places as the shader has room for.
const MOST_LEVELLED: int = 8

## The one in the tree, or null in a scene without streamed ground.
static var active: TerrainView = null

## What the ground looks like. Shared: each tile draws with a copy.
@export var ground: ShaderMaterial = preload("res://src/world/terrain_ground.tres")
## Where it is worn: in free roam, and in the story's world.
@export var free_ways: GroundWays = preload("res://src/world/ground/free_ways.tres")
@export var story_ways: GroundWays = preload("res://src/world/ground/story_ways.tres")

var _generator: TerrainGenerator
var _streaming: GroundStreaming
var _tree: TileTree
var _look: ShaderMaterial
var _worn: WornGround
var _heights: GroundHeights
var _drawing: GroundDrawing
var _shade: GroundShade
## Every tile that has its heights, drawn or not.
var _tiles: Dictionary[Vector3i, TerrainTile] = {}
var _drawn: Array[Vector3i] = []
var _wanted: Dictionary[Vector3i, bool] = {}
## Wanted tiles still to be made, the next one first.
var _missing: Array[Vector3i] = []
## The heights of the first of `_missing`, or null when not begun.
var _job: HeightJob
## Where the viewer was when `_wanted` was last worked out, canonical x and z.
var _looked_from: Vector2 = Vector2.INF
## Whether a tile has been made that may be drawn at once.
var _has_news: bool = false


func _init() -> void:
	add_child(OriginShiftFollower.new())
	_drawing = GroundDrawing.new()
	_shade = GroundShade.new()
	add_child(_drawing)
	add_child(_shade)


func _enter_tree() -> void:
	active = self
	global_position = WorldOrigin.to_local(Vector3.ZERO)


func _ready() -> void:
	set_process(DisplayServer.get_name() != HEADLESS)


func _exit_tree() -> void:
	if active == self:
		active = null


func _process(_delta: float) -> void:
	var solid: ChunkManager = ChunkManager.active
	var camera: Camera3D = get_viewport().get_camera_3d()
	if solid == null or camera == null:
		return
	if solid.generator != _generator:
		_start_over(solid)
	_shade.look_at_sun(_tiles)
	var at: Vector3 = camera.global_position
	RenderingServer.global_shader_parameter_set(EYE, Vector2(at.x, at.z))
	var canonical: Vector3 = WorldOrigin.to_world(at)
	var eye: Vector2 = Vector2(canonical.x, canonical.z)
	if not eye.distance_to(_looked_from) < _streaming.reselect_distance:
		_look_round(eye)
	while _step(solid.is_covered) and Time.get_ticks_usec() < solid.frame_deadline:
		pass
	if _has_news and _is_clear():
		_draw_best()


## Whether the ground is drawn as it looks from `world_position` (canonical),
## but for what the haze would hide. True where nothing is drawn at all.
func is_ready_round(world_position: Vector3) -> bool:
	if not is_processing():
		return true
	if _generator == null:
		return false
	var away: float = _looked_from.distance_to(Vector2(world_position.x, world_position.z))
	if ChunkManager.active != null and ChunkManager.active.is_covered and not _shade.is_done():
		# Looks right already, but costs more than it should.
		return false
	return away < _streaming.prefetch_distance and _is_clear() and not _has_news


## Tiles there are, drawn or waiting to be.
func tile_count() -> int:
	return _tiles.size()


## Another world, or the first: nothing drawn is right any more.
func _start_over(solid: ChunkManager) -> void:
	_generator = solid.generator
	_streaming = solid.streaming
	var terrain: TerrainSettings = solid.terrain
	_tree = TileTree.new(_streaming, terrain.pad)
	for key: Vector3i in _tiles.keys():
		_drop(key)
	_look = ground.duplicate()
	if _heights == null:
		_heights = GroundHeights.new()
	_tell_shape(_look, terrain.pad)
	_tell_shape(_shade.look(), terrain.pad)
	_look.set_shader_parameter(ROCK_FACING, Vector2(
		cos(deg_to_rad(terrain.rock_slope_full)), cos(deg_to_rad(terrain.rock_slope_start))
	))
	_tell_levelled(_generator.layout)
	_worn = (free_ways if _generator.layout == null else story_ways).worn_on(_generator)
	var crack_cell: float = STORY_CRACK_CELL if _generator.layout != null else (
		FREE_CRACK_CELLS[posmod(_generator.ground_seed, FREE_CRACK_CELLS.size())])
	_look.set_shader_parameter(CRACK_CELL, crack_cell)
	for node: Node in get_tree().get_nodes_in_group(LEVEL_GROUND):
		# The story lays a copy over the ground's own (HotGround).
		for look: Material in [node.get(&"material"), node.get(&"material_override")]:
			if look is ShaderMaterial:
				_worn.show_on(look, terrain.pad)
				look.set_shader_parameter(CRACK_CELL, crack_cell)
	_drawing.start_over(_look, _worn)
	_drawn.clear()
	_job = null
	_looked_from = Vector2.INF


## What the shaders of the ground and of its shade both have to know.
func _tell_shape(look: ShaderMaterial, pad: Rect2) -> void:
	look.set_shader_parameter(HEIGHT_MAPS, _heights.texture)
	look.set_shader_parameter(HEIGHTS_SIDE, TerrainTile.SIDE)
	look.set_shader_parameter(EDGE_HEIGHTS, TerrainTile.BORDER)
	look.set_shader_parameter(PAD_CLEARANCE, _streaming.pad_clearance)
	look.set_shader_parameter(PAD, Vector4(pad.position.x, pad.position.y, pad.end.x, pad.end.y))
	# The bigger tile takes over once its nearest point is so far away.
	var taken_over: float = 2.0 * TerrainTile.QUADS * _streaming.split_factor
	look.set_shader_parameter(
		MORPH_SPACINGS, Vector2(taken_over * _streaming.morph_start_share, taken_over)
	)
	look.set_shader_parameter(SKIRT_SPACINGS, _streaming.skirt_spacings)


## Where the ground has no cracks: none are in the way of the marks on a farm's.
func _tell_levelled(layout: SiteLayout) -> void:
	var places: PackedVector4Array = []
	var reach: PackedVector2Array = []
	for stamp: SiteStamp in layout.stamps if layout != null else ([] as Array[SiteStamp]):
		places.append(Vector4(stamp.centre.x, stamp.centre.y, stamp.run.x, stamp.run.y))
		reach.append(Vector2(stamp.inner_radius, stamp.outer_radius()))
	if places.size() > MOST_LEVELLED:
		push_warning("Only %d levelled places are drawn without cracks" % MOST_LEVELLED)
	_look.set_shader_parameter(LEVELLED_COUNT, mini(places.size(), MOST_LEVELLED))
	places.resize(MOST_LEVELLED)
	reach.resize(MOST_LEVELLED)
	_look.set_shader_parameter(LEVELLED_PLACES, places)
	_look.set_shader_parameter(LEVELLED_REACH, reach)


func _look_round(eye: Vector2) -> void:
	_looked_from = eye
	_wanted = _tree.wanted(eye)
	var begun: Vector3i = _missing[0] if _job != null else Vector3i.MIN
	_missing.clear()
	var away: Dictionary[Vector3i, float] = {}
	for key: Vector3i in _wanted:
		if not _tiles.has(key):
			_missing.append(key)
			# What is needed now comes before what will be soon.
			away[key] = _tree.distance_to(key, eye) + (0.0 if _wanted[key] else INF)
	_missing.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return away[a] < away[b])
	if _job != null and (_missing.is_empty() or _missing[0] != begun):
		_job = null
	_draw_best()


## Whether every tile needed now is there, but for those the haze hides.
func _is_clear() -> bool:
	if _missing.is_empty() or not _wanted[_missing[0]]:
		return true
	return _tree.distance_to(_missing[0], _looked_from) > _streaming.clear_distance


## Does one small piece of the work. Returns whether to go on in this frame. What
## will only be needed some steps from here has one piece of a frame while the
## world is hidden: more would keep the time from what the darkness waits for.
func _step(is_hidden: bool) -> bool:
	if is_hidden and not _missing.is_empty() and not _wanted[_missing[0]]:
		if _step_shade():
			return true
		_step_missing()
		return false
	return _step_missing() or _step_shade()


## Does a piece of the tiles that are missing. Returns whether there were any.
func _step_missing() -> bool:
	if _missing.is_empty():
		return false
	var key: Vector3i = _missing[0]
	if _job == null:
		_job = TerrainTile.plan(_generator, _tree.area_of(key))
	if _job.step(_streaming.rows_per_step):
		_missing.pop_front()
		_add(key, _job.get_heights())
		_job = null
	return true


func _add(key: Vector3i, heights: PackedFloat32Array) -> void:
	var tile: TerrainTile = TerrainTile.new(
		_tree.area_of(key), heights, _heights.take(heights), _streaming,
		key.z == _streaming.tile_sizes - 1
	)
	_tiles[key] = tile
	_has_news = _has_news or _wanted[key]
	_drawing.add(key, tile)
	_shade.add(tile)


## Finds out a little more about what the tiles keep the sun off. Returns
## whether there was anything to find out.
func _step_shade() -> bool:
	if _shade.is_done():
		return false
	if _shade.step(_streaming.shade_rows_per_step):
		_shade.show_tiles(_drawn, _tiles, _looked_from)
	return true


func _draw_best() -> void:
	_has_news = false
	_drawn = _tree.best(_looked_from, _tiles)
	# It goes on for a frame before anyone looks again, so a little further.
	_drawing.show_tiles(_drawn, _tiles, _looked_from, 1.5 * _streaming.reselect_distance)
	_shade.show_tiles(_drawn, _tiles, _looked_from)
	var is_drawn: Dictionary[Vector3i, bool] = {}
	for key: Vector3i in _drawn:
		is_drawn[key] = true
	for key: Vector3i in _tiles.keys():
		if not is_drawn.has(key) and not _wanted.has(key):
			_drop(key)


func _drop(key: Vector3i) -> void:
	var tile: TerrainTile = _tiles[key]
	_heights.give_back(tile.slot)
	_drawing.drop(key)
	_shade.drop(tile)
	_tiles.erase(key)
