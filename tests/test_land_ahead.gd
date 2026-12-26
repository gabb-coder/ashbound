extends StreamingCase
## A peer knows what stands on the land round its own player and the others before
## their rounds fly over it, and forgets it when they have gone. A round that is
## fired before that has its way planned while it flies.

const TEAMMATE: int = 7
const OTHER: int = 8
## Where they are, canonical chunks: far from the host and from each other.
const OUT_THERE: Vector2i = Vector2i(20, -14)
const ELSEWHERE: Vector2i = Vector2i(-24, 12)
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
## So many steps are more than any test here needs.
const ENOUGH_STEPS: int = 200000
const TICK: float = 1.0 / 60.0
const EYE_HEIGHT: float = 1.6
## What is there of the scenery when the darkness lifts, m
## (SceneryViewSettings.first_sight()).
const SHOWN: float = 100.0
const FAR_OUT: Vector2i = Vector2i(14, 12)
## Pieces of planning between two ticks while a round flies: a third of what
## GroundStreaming.planned_hurry is enough for on the machine this was made on.
const PIECES_A_TICK: int = 10
const PIECES_WITH_TIME: int = 30
## Pieces done while a round waits for them, in one tick. A chunk takes some 60,
## up to 500.
const MOST_WAITED_FOR: int = 20

var _ahead: LandAhead


func before_each() -> void:
	super()
	GameState.set_player_position(LOCAL, Vector3.ZERO)
	manager = ChunkManager.new()
	manager.scenery_rules = load("res://src/world/scenery/default_scenery_rules.tres")
	add_child(manager)
	# Worked by hand here, so that no frame of the test's own gets in between.
	_ahead = manager.find_children("*", "LandAhead", false, false)[0]
	_ahead.set_process(false)


## As in every frame. Without `own` this peer has no player just now.
func _follow(own: Vector3 = Vector3.INF) -> void:
	_ahead.follow(
		manager.scenery, own, GroundUsers.other_positions(manager.terrain), manager.streaming
	)


## The same world with nothing known of it.
func _new_plan() -> SceneryPlan:
	return SceneryPlan.new(manager.generator, manager.scenery_rules, manager.scenery.layout)


func _finish() -> void:
	for _step: int in ENOUGH_STEPS:
		if not _ahead.step():
			return
	fail_test("the land was never planned")


## Chunks a level line from `from` (canonical) crosses on `distance` m.
func _chunks_along(from: Vector3, way: Vector3, distance: float) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for metre: int in int(distance):
		var at: Vector3 = from + way * metre
		var coord: Vector2i = TerrainSettings.chunk_at(at.x, at.z)
		if not found.has(coord):
			found.append(coord)
	return found


func test_the_host_plans_as_far_as_a_round_flies() -> void:
	assert_true(manager.streaming.planned_distance >= RIFLE.max_range)
	add_teammate(TEAMMATE, on_ground(OUT_THERE, Vector2(20.0, -31.0)))
	_follow()
	assert_false(_ahead.is_done())
	_finish()
	assert_true(_ahead.is_done())
	var from: Vector3 = GameState.get_player_position(TEAMMATE)
	for turn: int in 16:
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 16.0)
		for coord: Vector2i in _chunks_along(from, way, RIFLE.max_range):
			assert_true(manager.scenery.has_cell(coord), "%v" % coord)
	assert_eq(manager.chunk_count(), 0, "planned only: nothing there is solid here")


func test_the_nearest_land_comes_first_whoever_is_there() -> void:
	add_teammate(TEAMMATE, on_ground(OUT_THERE))
	add_teammate(OTHER, on_ground(ELSEWHERE))
	_follow()
	for middle: Vector2i in [OUT_THERE, ELSEWHERE]:
		assert_false(manager.scenery.has_cell(middle))
	# Three by three round each of the two.
	while manager.scenery.kept.size() < 18:
		assert_true(_ahead.step())
	for middle: Vector2i in [OUT_THERE, ELSEWHERE]:
		for x: int in [-1, 0, 1]:
			for z: int in [-1, 0, 1]:
				assert_true(manager.scenery.has_cell(middle + Vector2i(x, z)))


func test_one_who_goes_on_has_only_the_new_land_planned() -> void:
	add_teammate(TEAMMATE, on_ground(OUT_THERE))
	_follow()
	_finish()
	var all: int = manager.scenery.kept.size()
	GameState.set_player_position(TEAMMATE, on_ground(OUT_THERE, Vector2(20.0, 0.0)))
	_follow()
	assert_true(_ahead.is_done(), "still the same chunk")
	GameState.set_player_position(TEAMMATE, on_ground(OUT_THERE + Vector2i(1, 0)))
	_follow()
	assert_between(all - manager.scenery.kept.size(), 1, 20, "one row, at the far side")
	_finish()
	assert_eq(manager.scenery.kept.size(), all)


func test_it_goes_with_the_player_but_not_before() -> void:
	add_teammate(TEAMMATE, on_ground(OUT_THERE))
	add_teammate(OTHER, on_ground(ELSEWHERE))
	_follow()
	for _step: int in 2000:
		_ahead.step()
	var plan: SceneryPlan = manager.scenery
	# As when a session goes on for long, over much other land.
	plan._cells.clear()
	plan._older.clear()
	assert_true(plan.has_cell(OUT_THERE))
	assert_true(plan.has_cell(ELSEWHERE))
	assert_same(plan.cell(OUT_THERE), plan.kept[OUT_THERE])
	GameState.remove_player(TEAMMATE)
	_follow()
	assert_false(plan.has_cell(OUT_THERE))
	assert_true(plan.has_cell(ELSEWHERE))
	GameState.remove_player(OTHER)
	_follow()
	assert_true(plan.kept.is_empty())
	assert_true(_ahead.is_done(), "nor is anything still being planned")
	assert_false(_ahead.step())


func test_another_world_is_planned_anew() -> void:
	add_teammate(TEAMMATE, on_ground(OUT_THERE))
	_follow()
	_finish()
	GameState.ground_seed = SEED + 1
	assert_false(manager.scenery.has_cell(OUT_THERE))
	_follow()
	assert_false(_ahead.is_done())


func test_everybody_plans_for_himself_and_only_the_host_all_for_others() -> void:
	var own: Vector3 = on_ground(ELSEWHERE)
	add_teammate(TEAMMATE, on_ground(OUT_THERE))
	assert_eq(GroundUsers.other_positions(manager.terrain).size(), 1)
	for is_client: bool in [false, true]:
		NetManager._is_client = is_client
		_follow(own)
		_finish()
		for turn: int in 8:
			var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 8.0)
			for coord: Vector2i in _chunks_along(own, way, RIFLE.max_range):
				assert_true(manager.scenery.kept.has(coord), "%v, round himself" % coord)
			var there: Array[Vector2i] = _chunks_along(
				on_ground(OUT_THERE), way, manager.streaming.planned_for_guest
			)
			for coord: Vector2i in there:
				assert_true(manager.scenery.kept.has(coord), "%v, near another" % coord)
			var furthest: Vector2i = _chunks_along(on_ground(OUT_THERE), way, RIFLE.max_range)[-1]
			assert_eq(manager.scenery.kept.has(furthest), not is_client, "%v" % furthest)
	NetManager._is_client = false


func test_land_near_him_and_another_is_as_urgent_as_the_others() -> void:
	var between: Vector2i = OUT_THERE + Vector2i(1, 0)
	add_teammate(TEAMMATE, on_ground(OUT_THERE + Vector2i(4, 0)))
	_follow(on_ground(OUT_THERE))
	while not manager.scenery.has_cell(between):
		_ahead.step()
		assert_true(_ahead._is_pressing)


func test_a_solo_player_has_his_land_planned_until_he_has_left() -> void:
	GameState.set_player_position(LOCAL, on_ground(OUT_THERE))
	_ahead._process(TICK)
	assert_false(_ahead.is_done())
	_finish()
	assert_true(manager.scenery.kept.has(OUT_THERE))
	GameState.clear_player_position(LOCAL)
	_ahead._process(TICK)
	assert_true(_ahead.is_done(), "in the menu nobody needs any")
	assert_true(manager.scenery.kept.is_empty())
	GameState.set_player_position(LOCAL, on_ground(ELSEWHERE))
	GameState.ground_seed = SEED + 1
	_ahead._process(TICK)
	assert_false(_ahead.is_done(), "and the next game begins anew")


func test_the_way_he_looks_comes_first() -> void:
	var own: Vector3 = on_ground(OUT_THERE)
	# What he stands on is loaded, and so known.
	manager.scenery.cell(OUT_THERE)
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT]:
		_follow(own)
		_ahead.look(own, way)
		while not _chunks_along(own, way, RIFLE.max_range).all(manager.scenery.has_cell):
			assert_true(_ahead.step())
			assert_true(_ahead._is_pressing, "nothing else gets in between")
		assert_false(manager.scenery.has_cell(OUT_THERE + Vector2i(0, 2)), "nor off to the side")


func test_what_he_does_not_look_at_gets_only_time_left_over() -> void:
	GameState.set_player_position(LOCAL, on_ground(OUT_THERE))
	manager.streaming = GroundStreaming.new()
	manager.streaming.planned_budget = 100.0
	manager.frame_deadline = 0
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	camera.global_position = WorldOrigin.to_local(on_ground(OUT_THERE))
	for frame: int in 200:
		_ahead._process(TICK)
	assert_true(manager.scenery.has_cell(OUT_THERE + Vector2i.UP * 4), "where he looks")
	assert_false(manager.scenery.has_cell(OUT_THERE + Vector2i.DOWN * 2), "behind him")
	manager.frame_deadline = Time.get_ticks_usec() + 60000000
	manager.is_covered = true
	_ahead._process(TICK)
	assert_false(_ahead.is_done(), "the darkness does not wait for that")
	manager.is_covered = false
	_ahead._process(TICK)
	assert_true(_ahead.is_done())


## A level round from `from`, or one turned up just so far that no hill is in
## its way.
func _low_shot(from: Vector3, way: Vector3) -> Shot:
	for half_degrees: int in 60:
		var aim: Vector3 = way.rotated(way.cross(Vector3.UP), deg_to_rad(half_degrees * 0.5))
		var flight: Ballistics = Ballistics.new(aim, RIFLE)
		var is_clear: bool = true
		for off: Vector3 in flight.path_between(0.0, flight.get_end_time()):
			var at: Vector3 = from + off
			is_clear = is_clear and at.y > manager.generator.height_at(at.x, at.z) + 0.5
		if is_clear:
			return Shot.create(from, aim, 0.0, RIFLE, LOCAL)
	return Shot.create(from, way, 0.0, RIFLE, LOCAL)


## Fires `shot` and flies it to its end, with `pieces` of planning after every
## tick. Returns the most that had to be done inside one, and how many chunks it
## was that nobody had known.
func _fire(shot: Shot, pieces: int) -> Vector2i:
	var far: FarScenery = WorldRay.far_scenery
	far.begun = _ahead.begun
	var most: int = 0
	var before: int = far.late_pieces
	Combat.rounds.launch(shot)
	var unknown: int = _ahead._awaited.size()
	while true:
		most = maxi(most, far.late_pieces - before)
		before = far.late_pieces
		if Combat.rounds.get_round_count() == 0:
			return Vector2i(most, unknown)
		for piece: int in pieces:
			_ahead.step()
		Combat.rounds._physics_process(TICK)
	return Vector2i.ZERO


func test_no_tick_plans_whole_chunks_when_he_fires_soon_after_the_darkness() -> void:
	var unknown: int = 0
	for middle: Vector2i in [Vector2i.ZERO, FAR_OUT]:
		var at: Vector3 = on_ground(middle)
		for turn: int in 4:
			manager.scenery = _new_plan()
			manager._stand_in_for_missing_ground()
			for offset: Vector2i in ChunkReach.offsets_within(SHOWN):
				manager.scenery.cell(middle + offset)
			_follow(at)
			var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 4.0)
			var shot: Shot = _low_shot(at + Vector3.UP * EYE_HEIGHT, way)
			# He looks elsewhere till then: nothing on its way is known by luck.
			_ahead.look(at, -way)
			var told: Vector2i = _fire(shot, PIECES_WITH_TIME)
			unknown += told.y
			assert_lt(told.x, MOST_WAITED_FOR, "from %v, turned %d" % [middle, turn * 90])
	assert_gt(unknown, 16, "and there was much to be planned")


func test_a_round_lands_in_the_same_place_however_much_is_known() -> void:
	var landed: Array[Vector3] = []
	var take: Callable = func(
		_shot: Shot, hit: HitscanResult, _velocity: Vector3, _owned: bool
	) -> void: landed.append(hit.end_position)
	Combat.rounds.round_landed.connect(take)
	var from: Vector3 = on_ground(FAR_OUT) + Vector3.UP * EYE_HEIGHT
	var places: Array[Array] = []
	var waited_for: Array[int] = []
	for pieces: int in [0, PIECES_A_TICK, ENOUGH_STEPS]:
		manager.scenery = _new_plan()
		manager._stand_in_for_missing_ground()
		_follow(from)
		waited_for.append(0)
		landed.clear()
		for turn: int in 8:
			var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 8.0)
			waited_for[-1] += _fire(_low_shot(from, way), pieces).x
			_fire(Shot.create(from, way, 0.0, RIFLE, LOCAL), pieces)
		places.append(landed.duplicate())
	Combat.rounds.round_landed.disconnect(take)
	assert_gt(places[0].size(), 4)
	assert_eq(places[1], places[0])
	assert_eq(places[2], places[0])
	assert_gt(waited_for[0], waited_for[1], "what is done in between is not done again")
	assert_gt(waited_for[1], waited_for[2])


func test_what_a_ray_finishes_is_what_was_begun() -> void:
	_follow(on_ground(OUT_THERE))
	for piece: int in PIECES_A_TICK:
		_ahead.step()
	var coord: Vector2i = _ahead._begun.keys()[0]
	var alone: SceneryPlan = _new_plan()
	var job: SceneryJob = alone.plan_cell(coord)
	var whole: int = 1
	while not job.step():
		whole += 1
	WorldRay.far_scenery.begun = _ahead.begun
	var middle: Vector2 = SceneryPlan.chunk_area(coord).get_center()
	var ground: float = manager.generator.height_at(middle.x, middle.y)
	WorldRay.far_scenery.cast(
		Vector3(middle.x, ground + 4.0, middle.y), Vector3(middle.x, ground, middle.y)
	)
	assert_eq(WorldRay.far_scenery.late_pieces, whole - PIECES_A_TICK)
	var asked: Array[Vector2i] = [coord]
	assert_eq(manager.scenery.digest(asked), alone.digest(asked))
	_finish()
	assert_same(manager.scenery.kept[coord], manager.scenery.cell(coord))


func test_nothing_begun_is_left_half_done() -> void:
	var left: Array[SceneryJob] = []
	_follow(on_ground(OUT_THERE))
	for middle: Vector2i in [ELSEWHERE, FAR_OUT, OUT_THERE + Vector2i.ONE * 12]:
		for piece: int in PIECES_WITH_TIME:
			_ahead.step()
		_follow(on_ground(middle))
		left.append_array(_ahead._begun.values())
	assert_gt(left.size(), 2)
	assert_eq(_ahead._begun.size(), 3, "kept, though nobody is there any more")
	_finish()
	assert_true(_ahead.is_done())
	GameState.set_player_position(LOCAL, on_ground(OUT_THERE + Vector2i.ONE * 12))
	manager.frame_deadline = Time.get_ticks_usec() + 60000000
	_ahead._process(TICK)
	assert_true(left.all(func(job: SceneryJob) -> bool: return job.is_done()))
	assert_true(_ahead._begun.is_empty())
	assert_false(manager.scenery.kept.has(OUT_THERE), "and not kept once it is known")
	_follow(on_ground(OUT_THERE + Vector2i.ONE * 20))
	_ahead.step()
	left.assign(_ahead._begun.values())
	assert_eq(left.size(), 1)
	manager.scenery = _new_plan()
	_follow()
	assert_true(left[0].is_done(), "nor when the world is another one")


func test_the_way_of_a_round_is_no_hurry_once_it_has_landed() -> void:
	var from: Vector3 = on_ground(FAR_OUT) + Vector3.UP * EYE_HEIGHT
	GameState.set_player_position(LOCAL, from)
	_ahead._process(TICK)
	Combat.rounds.launch(_low_shot(from, Vector3.RIGHT))
	assert_false(_ahead._awaited.is_empty())
	assert_eq(_ahead._least_time(), manager.streaming.planned_hurry)
	Combat.rounds.clear()
	_ahead._process(TICK)
	assert_true(_ahead._awaited.is_empty())


func test_it_works_by_itself_and_stops_with_the_frames_time() -> void:
	add_teammate(TEAMMATE, on_ground(OUT_THERE))
	manager.streaming = GroundStreaming.new()
	manager.streaming.budget = 0.0
	manager.streaming.planned_budget = 0.0
	_ahead.set_process(true)
	await wait_process_frames(3)
	assert_false(_ahead.is_done())
	assert_lt(manager.scenery.kept.size(), 3, "a step a frame when there is no time")


func test_it_has_time_of_its_own_while_the_host_is_busy() -> void:
	add_teammate(TEAMMATE, on_ground(OUT_THERE))
	manager.streaming = GroundStreaming.new()
	manager.streaming.budget = 0.0
	# A chunk takes dozens of steps: with one a frame none would be done here.
	manager.streaming.planned_budget = 100.0
	_ahead.set_process(true)
	await wait_process_frames(4)
	assert_gt(manager.scenery.kept.size(), 0)
