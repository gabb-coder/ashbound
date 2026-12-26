class_name SceneryView
extends Node3D
## Draws the scenery of the open land (ChunkManager.scenery) on every peer, for
## its own camera: what stands there is solid whether it is drawn or not. Its
## place in the tree is right after the TerrainView: they share the frame's
## time for new ground.
##
## What stands about by the thousand is in ScatterRings, the places are in
## PlaceViews, the lines in LineViews. All are made a little each frame, well
## before the eye is where it would miss them, in the order SceneryTurns has.
## Whoever hides the world waits for what is near, and a moment longer for what
## is large further off. What of that is still missing then grows up while the
## player looks, and until it is there it gets what time the frames can spare.
##
## Does nothing where nothing is drawn (headless).
##
## Stands at the canonical origin, like the ChunkManager.

const READY_GROUP: StringName = SceneryViewSettings.READY_GROUP
const RENDER_LAYER: int = SceneryViewSettings.RENDER_LAYER
const HEADLESS: String = "headless"
## The eye was put down elsewhere if it is so far from where it was, m.
const LEAP: float = 100.0

## The one in the tree, or null in a scene without scenery.
static var active: SceneryView = null

@export var settings: SceneryViewSettings = preload(
	"res://src/world/scenery/view/default_scenery_view.tres"
)
## Draws less, and less far.
@export var in_browser: bool = OS.has_feature("web")

## What a figure looks like: takes its id and `in_browser`, returns a
## ScatterLook. Another one is for tests.
var look_of: Callable = ScatterKit.look

var _plan: SceneryPlan
var _rings: ScatterRings
var _places: PlaceViews
var _lines: LineViews
var _blocks: PlaceBlocks
var _warm_up: SceneryWarmUp
var _veiled: VeiledEye
var _turns: SceneryTurns
var _time: SceneryTime
## Figures whose looks are still to be had.
var _figures: Array[StringName] = []
var _eye: Vector2 = Vector2.INF
## Whether anything may still be missing for an eye at `_eye`.
var _has_work: bool = false
## How much longer the darkness may wait for what is large and not near, µs.
var _ahead: int = 0


func _init() -> void:
	add_child(OriginShiftFollower.new())
	add_to_group(READY_GROUP)


func _enter_tree() -> void:
	active = self
	global_position = WorldOrigin.to_local(Vector3.ZERO)


func _ready() -> void:
	_veiled = VeiledEye.new(settings)
	_time = SceneryTime.new(settings, in_browser)
	set_process(DisplayServer.get_name() != HEADLESS)


func _exit_tree() -> void:
	get_viewport().disable_3d = false
	if active == self:
		active = null


func _process(delta: float) -> void:
	var solid: ChunkManager = ChunkManager.active
	var camera: Camera3D = get_viewport().get_camera_3d()
	if solid == null or camera == null:
		return
	if solid.scenery != _plan:
		_start_over(solid.scenery)
	if _plan == null:
		return
	_warm_up.show_to(camera)
	var canonical: Vector3 = WorldOrigin.to_world(camera.global_position)
	_look_from(Vector2(canonical.x, canonical.z))
	# There are a hundred rings to ask: not where nobody waits for the answer.
	var is_near_there: bool = (
		(solid.is_covered or not _turns.is_past_large()) and is_made_round(canonical)
	)
	if is_near_there:
		_turns.leave_near()
	if solid.is_covered:
		_ahead = _ahead if is_near_there else roundi(settings.ahead_time * 1000.0)
	var is_all_there: bool = solid.is_covered and is_near_there and _is_ahead_done()
	_veiled.follow(
		get_viewport(), solid.is_covered, _warm_up.is_shown(),
		is_all_there and _are_others_there(canonical)
	)
	_rings.grow(delta, solid.is_covered)
	if _places.grow(delta, solid.is_covered):
		_turns.ask_again()
		_has_work = true
	# The rest waits for the light: till then it would only keep others from
	# what the darkness still waits for.
	if not _has_work or is_all_there:
		return
	var began: int = Time.get_ticks_usec()
	var is_late: bool = _is_late()
	_turns.tell_near(is_late)
	var until: int = maxi(solid.frame_deadline, began + _time.in_frame(
		settings, is_late, _turns.is_large_missing(),
		0.0 if solid.is_covered else SceneryTime.covered_in(get_tree()), GameState.menu_open,
		delta, solid.is_covered
	))
	if solid.is_covered and is_near_there:
		until = mini(until, began + _ahead)
	while _has_work:
		_has_work = _step()
		if Time.get_ticks_usec() >= until:
			break
	if solid.is_covered and is_near_there:
		_ahead -= Time.get_ticks_usec() - began


## Whether the scenery near `world_position` (canonical) is drawn as it looks
## from there: all that may be missing is far off, and little of it large. True
## where nothing is drawn at all.
func is_ready_round(world_position: Vector3) -> bool:
	if not is_processing() or ChunkManager.active == null:
		return true
	if ChunkManager.active.scenery != _plan:
		return false
	return _plan == null or (
		is_made_round(world_position) and _veiled.has_settled()
		and (not ChunkManager.active.is_covered or _is_ahead_done())
	)


## What is drawn, for whoever counts it; null before there was any scenery.
func rings() -> ScatterRings:
	return _rings


func places() -> PlaceViews:
	return _places


func lines() -> LineViews:
	return _lines


## Whether all scenery is there that should be seen from `world_position`
## nearer than `within` m; by itself what the world is not shown without.
func is_made_round(world_position: Vector3, within: float = settings.first_sight()) -> bool:
	return (
		_eye.distance_to(Vector2(world_position.x, world_position.z)) < settings.look_every * 2.0
		and _figures.is_empty() and _warm_up.is_done() and _rings.is_ready(_eye, within)
		and _places.is_ready(_eye, within) and _lines.is_ready(_eye, within)
	)


## Begins anew if the eye, now at `eye`, has moved.
func _look_from(eye: Vector2) -> void:
	if eye.distance_to(_eye) < settings.look_every:
		return
	if not eye.distance_to(_eye) < LEAP:
		_arrive()
	_eye = eye
	_turns.begin(eye)
	_has_work = true


## What is large comes before the rest once more.
func _arrive() -> void:
	_time.arrive()
	_turns.arrive()


## Whether the darkness has waited long enough for what is large and not near.
func _is_ahead_done() -> bool:
	return _ahead <= 0 or not _has_work or _turns.is_past_large()


## Whether something is missing so near that it is worth a few slower frames.
func _is_late() -> bool:
	var near: float = settings.first_sight()
	return not _figures.is_empty() or _rings.is_late(_eye, near) or _places.is_late(near)


## Whether the ground is there, and whatever else is waited for.
func _are_others_there(world_position: Vector3) -> bool:
	var ground: TerrainView = TerrainView.active
	return (
		(ground == null or ground.is_ready_round(world_position))
		and get_tree().get_nodes_in_group(READY_GROUP).all(func(view: Node) -> bool:
			return view == self or view.call(&"is_ready_round", world_position))
	)


## Another world, or the first.
func _start_over(plan: SceneryPlan) -> void:
	_plan = plan
	_eye = Vector2.INF
	_has_work = false
	if plan == null:
		get_viewport().disable_3d = false
	elif _rings == null:
		_make_parts()
	for part: Node3D in [_rings, _places, _lines]:
		if part != null:
			part.visible = plan != null
	if plan == null:
		return
	_rings.start_over(plan)
	_places.start_over(plan)
	_lines.start_over(plan)
	_blocks.start_over(plan)
	_arrive()


func _make_parts() -> void:
	_rings = ScatterRings.new(settings, in_browser)
	_places = PlaceViews.new(settings, in_browser, _rings.plan_chunk)
	_lines = LineViews.new(settings, in_browser)
	_blocks = PlaceBlocks.new(settings, in_browser, _rings.plan_chunk)
	_warm_up = SceneryWarmUp.new(settings)
	for part: Node3D in [_rings, _places, _lines, _warm_up]:
		add_child(part)
	_figures = ScatterKit.figures()
	_turns = SceneryTurns.new(settings, _rings, _places, _lines, _step_level)


func _step_level(eye: Vector2, within: float) -> bool:
	return get_tree().get_nodes_in_group(SceneryViewSettings.LEVEL_GROUP).any(
		func(place: Node) -> bool: return place.call(&"step_plain", eye, within))


## Does one small piece of the work. Returns whether there is more.
func _step() -> bool:
	if not _figures.is_empty():
		var figure: StringName = _figures.pop_front()
		_rings.add_figures([figure], look_of.call(figure, in_browser))
		if _figures.is_empty():
			_blocks.add_to(_rings)
			_lines.add_to(_rings)
		return true
	if not _warm_up.step():
		return true
	return _turns.step(_eye)
