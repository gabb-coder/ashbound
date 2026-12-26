class_name SceneryPlace
extends Node3D
## A SceneryArrangement in the world: solid on every peer as soon as it is in
## the tree, and drawn where anything is drawn. It has no life of its own: it
## stands where its parent does, and goes along when the origin shifts.
##
## It is drawn in a few large blocks, whatever it is made up of: thirty
## buildings of five materials each would be hundreds of draws. A block is
## seen in full near by and as one plain mesh from afar. They are joined a
## little each frame, in the time the ground leaves (ChunkManager), the nearest
## to the player first, and whoever shows the world waits for those near him.
## The plain meshes of the others are the SceneryView's work too (PlainBlocks).

const HEADLESS: String = "headless"
## How much larger the blocks get while there are too many of them.
const WIDEN: float = 1.25
## One step is done in any frame: of a plain mesh so many boxes are drawn in it.
const BOXES_A_STEP: int = 1
## Runs after the SceneryView: by then the frame's time for new ground is set.
const LATE: int = 1

@export var arrangement: SceneryArrangement
## For a place whose solids are part of the level already.
@export var solids_off: bool = false
@export_group("Drawing")
## Side of a block, m, and the most blocks there may be: with more, they get
## larger.
@export var block_side: float = 64.0
@export var most_blocks: int = 6
## About how many triangles the plain mesh of a block may have: there may be
## five buildings in one.
@export var far_triangles: int = 1500
## Spent on joining what is near in every frame while the world is not shown yet
## (ChunkManager.is_covered), ms, even if the ground takes all the time that is
## meant for both. 0: one step at least. A place of many pieces wants some.
@export var least_time: float = 0.0
@export var settings: SceneryViewSettings = preload(
	"res://src/world/scenery/view/default_scenery_view.tres"
)
@export var in_browser: bool = OS.has_feature("web")

var _pieces: Array[SceneryPiece] = []
var _blocks: Array[PlaceView] = []
## Those that are still to be joined, the one at work first, and where each lies
## in the place's own frame, x and z.
var _missing: Array[PlaceView] = []
var _areas: Dictionary[PlaceView, Rect2] = {}
var _plain: PlainBlocks
var _is_at_work: bool = false
## Whether that is on its full mesh, else on the plain one.
var _works_near: bool = false
## Where it was last looked at from, in its own frame, x and z.
var _seen_from: Vector2 = Vector2.ZERO


func _init() -> void:
	process_priority = LATE


func _enter_tree() -> void:
	if arrangement == null or not _pieces.is_empty():
		return
	_pieces = arrangement.pieces(_ground_at)
	if not solids_off:
		for body: StaticBody3D in SceneryBodies.make(solids()):
			add_child(body)
	if DisplayServer.get_name() != HEADLESS:
		start_drawing()


func _ready() -> void:
	set_process(not _missing.is_empty())


func _process(delta: float) -> void:
	_plain.grow(delta)
	var streamed: ChunkManager = ChunkManager.active
	var until: int = Time.get_ticks_usec() + roundi(least_time * 1000.0)
	if streamed != null:
		_see_from_camera()
		if not _missing.all(_can_wait):
			if not streamed.is_covered:
				until = Time.get_ticks_usec() + settings.least_usec(true, in_browser)
		elif streamed.is_covered:
			# Others are still waited for, and this would only take their time.
			return
		else:
			until = 0
		until = maxi(until, streamed.frame_deadline)
	while _step() and Time.get_ticks_usec() < until:
		pass


## What it is made of, in its own frame.
func pieces() -> Array[SceneryPiece]:
	return _pieces


## Where it is solid, in its own frame, in as few boxes as will do.
func solids() -> Array[ScenerySolid]:
	var all: Array[ScenerySolid] = []
	for piece: SceneryPiece in _pieces:
		all.append_array(SceneryKit.solids(piece))
	return SolidJoin.joined(all)


## Draws it from now on, block by block. It does so by itself where there is
## a screen.
func start_drawing() -> void:
	add_to_group(SceneryViewSettings.READY_GROUP)
	add_to_group(SceneryViewSettings.LEVEL_GROUP)
	_plain = PlainBlocks.new(settings, _away_from)
	if not arrangement.lines.is_empty():
		var ropes: RopeView = RopeView.new()
		ropes.take(arrangement.ropes(_ground_at))
		add_child(ropes)
	var shares: Dictionary[Vector2i, Array] = _in_blocks()
	for square: Vector2i in shares:
		var own: Array[SceneryPiece] = []
		own.assign(shares[square])
		var block: PlaceView = PlaceView.new(settings, in_browser)
		block.far_triangles = far_triangles
		# Only FarPlaces draws what a place is from very far off.
		block.coarse_triangles = 0
		block.far_boxes_a_step = BOXES_A_STEP
		block.take(own, Transform3D.IDENTITY, false)
		_blocks.append(block)
		_missing.append(block)
		_areas[block] = PlainBlocks.area_of(own)
		_plain.add(block)
		add_child(block)
	set_process(true)


## Whether all of it is drawn that is near `world_position` (canonical): as
## near as SceneryView has everything there before the world is shown.
func is_ready_round(world_position: Vector3) -> bool:
	if _missing.is_empty():
		return true
	_see_from(WorldOrigin.to_local(world_position))
	return _missing.all(_can_wait)


func blocks() -> Array[PlaceView]:
	return _blocks


## For whoever makes what is large first (SceneryViewSettings.LEVEL_GROUP).
func step_plain(eye: Vector2, within: float) -> bool:
	return _plain.step(eye, within)


func _see_from_camera() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		_see_from(camera.global_position)


func _see_from(at: Vector3) -> void:
	var own: Vector3 = global_transform.affine_inverse() * at
	_seen_from = Vector2(own.x, own.z)


## Does one small piece of the work. Returns whether there is more. What is
## seen of a block from where the player is comes first; what it looks like from
## elsewhere comes once every block has that.
func _step() -> bool:
	if _missing.is_empty():
		set_process(_plain.are_growing())
		return false
	if not _is_at_work:
		_put_soonest_first()
		_works_near = _wants_near(_missing[0])
		_is_at_work = true
	var block: PlaceView = _missing[0]
	if _works_near:
		block.step_near()
		_is_at_work = not block.is_near_there()
	elif block.is_far_there():
		_is_at_work = false
	else:
		block.step_far()
		_is_at_work = not block.is_far_there()
		if not _is_at_work and _away(block) > settings.first_sight():
			_plain.come_up(block)
	if block.is_near_there() and block.is_far_there():
		_missing.pop_front()
	set_process(not _missing.is_empty() or _plain.are_growing())
	return not _missing.is_empty()


## Whether nobody misses what `block` lacks before the world is shown.
func _can_wait(block: PlaceView) -> bool:
	return _away(block) > settings.first_sight() or not _is_missed(block)


## Whether `block` is not there as it looks from where the player is.
func _is_missed(block: PlaceView) -> bool:
	return not (block.is_near_there() if _looks_near(block) else block.is_far_there())


## Which of its two meshes comes first, or next. Further off the plain one is
## better than nothing, and soon made.
func _wants_near(block: PlaceView) -> bool:
	return not block.is_near_there() and (
		block.is_far_there() or _looks_near(block) and _away(block) <= settings.first_sight()
	)


## Whether the player sees `block` in full, or will after a few steps.
func _looks_near(block: PlaceView) -> bool:
	var away: float = _areas[block].get_center().distance_to(_seen_from)
	return away <= block.near_reach() + settings.look_for_places_every


## The nearest that is missed, or else the nearest. Only that one is looked for:
## to put all in order for every one that is begun takes longer than the work.
func _put_soonest_first() -> void:
	var soonest: int = 0
	var least: Vector2 = Vector2.INF
	for index: int in _missing.size():
		var block: PlaceView = _missing[index]
		var wait: Vector2 = Vector2(0.0 if _is_missed(block) else 1.0, _away(block))
		if wait < least:
			least = wait
			soonest = index
	var next: PlaceView = _missing[soonest]
	_missing[soonest] = _missing[0]
	_missing[0] = next


## How far `block` is from whoever asked last, m.
func _away(block: PlaceView) -> float:
	return RoundTheEye.nearest(_areas[block], _seen_from)


func _away_from(block: PlaceView, eye: Vector2) -> float:
	_see_from(WorldOrigin.to_local(Vector3(eye.x, 0.0, eye.y)))
	return _away(block)


## The pieces by the square their middles are in.
func _in_blocks() -> Dictionary[Vector2i, Array]:
	var side: float = block_side
	while true:
		var found: Dictionary[Vector2i, Array] = {}
		for piece: SceneryPiece in _pieces:
			var at: Vector3 = piece.at.origin
			found.get_or_add(Vector2i(floori(at.x / side), floori(at.z / side)), []).append(piece)
		if found.size() <= maxi(most_blocks, 4):
			return found
		side *= WIDEN
	return {}


## How high the ground is at `x`, `z` of its own frame, in that frame. Without
## streamed ground (a test, the yard before it is there) it is level at 0.
func _ground_at(x: float, z: float) -> float:
	var streamed: ChunkManager = ChunkManager.active
	if streamed == null or streamed.generator == null:
		return 0.0
	var at: Vector3 = WorldOrigin.to_world(global_transform * Vector3(x, 0.0, z))
	return streamed.ground_height(at) - at.y
