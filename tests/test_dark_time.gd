extends SceneryViewCase
## How much work the darkness over the world waits for (GroundVeil): at the
## start, a kilometre off and back in the yard, with the ground, the yard's works
## and the scenery there really are. And what is there when it lifts.

const YARD: PackedScene = preload("res://src/world/yard/yard_works.tscn")
const VEIL: PackedScene = preload("res://src/ui/ground_veil.tscn")
const START: Vector3 = Vector3.ZERO
const FAR_OUT: Vector3 = Vector3(900.0, 0.0, 800.0)
## The work until it lifts, ms of one thread. Allowed are 2.0 s at the start,
## 1.5 s far out and 1.0 s back in the yard where nothing else runs; twice that
## here, for a machine that others use too.
const MOST_AT_START: float = 4000.0
const MOST_FAR_OUT: float = 3000.0
const MOST_BACK: float = 2000.0
## What stands within so many metres must be there then.
const NEAR: float = 100.0
const MOST_FRAMES: int = 3000
const SCHEDSTAT: String = "/proc/thread-self/schedstat"

var veil: GroundVeil
var ground: TerrainView
var yard: SceneryPlace


func after_each() -> void:
	_let_go()
	super()


func test_the_darkness_waits_for_little_and_what_is_near_is_there_then() -> void:
	for in_browser: bool in [true, false]:
		_make_world(in_browser)
		var where: String = "browser" if in_browser else "desktop"
		assert_lt(_put_down(START, where + ", start"), MOST_AT_START)
		assert_lt(_put_down(FAR_OUT, where + ", 1200 m off"), MOST_FAR_OUT)
		if in_browser:
			_assert_the_rest_comes(FAR_OUT)
		assert_lt(_put_down(START, where + ", back in the yard"), MOST_BACK)
		_let_go()
		view.free()
		manager.free()


func _let_go() -> void:
	for node: Node in [veil, ground, yard]:
		if node != null:
			node.free()
	veil = null
	ground = null
	yard = null


func _make_world(in_browser: bool) -> void:
	make_view(in_browser)
	fill(RULES.layout_of(false, SEED))
	manager.set_process(false)
	manager.set_physics_process(false)
	view.set_process(false)
	ground = TerrainView.new()
	add_child(ground)
	ground.set_process(true)
	yard = YARD.instantiate()
	for place: SceneryPlace in _places():
		place.in_browser = in_browser
	add_child(yard)
	for place: SceneryPlace in _places():
		place.start_drawing()
	veil = VEIL.instantiate()
	veil.set_process(false)
	add_child(veil)


## Puts the player down at `at` and goes on frame by frame until he sees the
## world. Returns how much work that was, ms.
func _put_down(at: Vector3, what: String) -> float:
	at.y = manager.ground_height(at)
	look_from(at)
	GameState.set_player_position(LOCAL, at)
	veil._process(TICK)
	assert_true(veil.is_down(), "%s: it falls" % what)
	var before: float = _worked()
	var frames: int = 0
	view.set_process(true)
	while veil.is_down() and frames < MOST_FRAMES:
		manager._physics_process(TICK)
		manager._process(TICK)
		ground._process(TICK)
		view._process(TICK)
		for place: SceneryPlace in _places():
			if place.is_processing():
				place._process(TICK)
		veil._process(TICK)
		frames += 1
	var spent: float = _worked() - before
	gut.p("%s: dark for %d frames, %.0f ms of work" % [what, frames, spent])
	assert_false(veil.is_down(), "%s: it lifts" % what)
	_assert_near_is_there(at)
	return spent


func _assert_near_is_there(at: Vector3) -> void:
	var eye: Vector2 = Vector2(at.x, at.z)
	for ring: ScatterRing in view.rings().rings():
		assert_false(ring.is_late(eye, NEAR), str(ring.figures))
	for site: ScenerySite in manager.scenery.sites_within(eye, NEAR):
		var there: Vector2 = Vector2(site.at.origin.x, site.at.origin.z)
		var found: Array[PlaceView] = view.places().views().filter(
			func(place: PlaceView) -> bool: return place.middle().distance_to(there) < 0.1
		)
		assert_eq(found.size(), 1)
		assert_true(found.all(func(place: PlaceView) -> bool: return place.is_near_there()))
	for place: SceneryPlace in _places():
		for block: PlaceView in place.blocks():
			if place._away_from(block, eye) <= NEAR:
				assert_false(place._is_missed(block), "%s, a block" % place.name)


## What is far off was let go of or never there: it comes in the time after.
func _assert_the_rest_comes(at: Vector3) -> void:
	assert_false(view.is_made_round(at, view.settings.far_to), "that is what is not waited for")
	draw_all()
	assert_true(view.is_made_round(at, view.settings.far_to))


func _places() -> Array[SceneryPlace]:
	return [yard, yard.get_node(^"Litter"), yard.get_node(^"Beyond")]


## Work of this thread so far, ms: not what others kept it waiting. Where that
## is not told, the time.
static func _worked() -> float:
	var told: FileAccess = FileAccess.open(SCHEDSTAT, FileAccess.READ)
	if told == null:
		return Time.get_ticks_usec() / 1000.0
	return told.get_line().get_slice(" ", 0).to_float() / 1.0e6
