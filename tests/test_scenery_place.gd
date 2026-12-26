extends GutTest
## A works yard or the fields round a farm: solid on every peer, drawn in a few
## blocks where there is a screen, and gone with its node.

const TICK: float = 1.0 / 60.0
const SIDE: float = 20.0
const COLUMNS: int = 12
const ROWS: int = 9
const HIGH: float = 3.0
const ENOUGH_STEPS: int = 2000

var place: SceneryPlace


func before_each() -> void:
	place = SceneryPlace.new()
	place.arrangement = _rows_of_blocks()


func after_each() -> void:
	if is_instance_valid(place):
		place.free()


func test_it_is_solid_and_draws_nothing_without_a_screen() -> void:
	add_child(place)
	assert_eq(_blocks_a_ray(Vector3.ZERO), true)
	assert_false(place.is_processing())
	assert_false(place.is_in_group(SceneryView.READY_GROUP), "nobody waits for it")
	assert_eq(place.blocks().size(), 0)
	assert_eq(place.find_children("*", "GeometryInstance3D", true, false).size(), 0)


func test_it_is_solid_where_its_parent_stands_and_goes_with_it() -> void:
	var yard: Node3D = add_child_autofree(Node3D.new())
	yard.position = Vector3(300.0, 0.0, -80.0)
	yard.add_child(place)
	assert_true(_blocks_a_ray(yard.position))
	assert_false(_blocks_a_ray(Vector3.ZERO))
	var at: Vector3 = yard.position
	place.free()
	await wait_physics_frames(1)
	assert_false(_blocks_a_ray(at), "gone with the node")


func test_it_can_leave_being_solid_to_the_level() -> void:
	place.solids_off = true
	add_child(place)
	assert_false(_blocks_a_ray(Vector3.ZERO))
	assert_eq(place.solids().size(), COLUMNS * ROWS, "known all the same")


func test_it_is_drawn_in_a_few_blocks_with_everything_in_them() -> void:
	add_child(place)
	place.start_drawing()
	assert_true(place.is_in_group(SceneryView.READY_GROUP))
	assert_false(place.is_ready_round(Vector3.ZERO))
	var steps: int = 0
	while place.is_processing() and steps < ENOUGH_STEPS:
		place._process(TICK)
		steps += 1
	assert_gt(steps, COLUMNS * ROWS, "a little each frame")
	assert_true(place.is_ready_round(Vector3.ZERO))
	assert_false(place.is_processing(), "and nothing once it is done")
	assert_between(place.blocks().size(), 1, place.most_blocks)
	var full: int = 0
	var plain: int = 0
	for block: PlaceView in place.blocks():
		assert_true(block.is_near_there())
		plain += ScatterSheet.triangles_of(block._far.mesh)
		assert_lte(ScatterSheet.triangles_of(block._far.mesh), place.far_triangles + 12)
		for figure: MeshInstance3D in block._near:
			full += ScatterSheet.triangles_of(figure.mesh)
			assert_eq(figure.layers, SceneryView.RENDER_LAYER)
			assert_eq(figure.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var each: int = ScatterSheet.triangles_of(SceneryBlocks.mesh())
	assert_gte(full, COLUMNS * ROWS * each)
	assert_gte(plain, COLUMNS * ROWS * each)


## Only FarPlaces draws the outline of a place that is very far off, and it does
## not know these.
func test_no_outline_is_worked_out_that_nobody_draws() -> void:
	add_child(place)
	place.start_drawing()
	var large: int = 0
	for block: PlaceView in place.blocks():
		while block.wants_far():
			block.step_far()
		var plain: Array = block.far_surface(false)
		large += int(plain[Mesh.ARRAY_INDEX].size() / 3 > place.settings.coarse_triangles)
		assert_true(is_same(block.far_surface(true), plain))
	assert_gt(large, 0, "some would have one")


func test_what_is_near_comes_first_and_the_rest_is_not_waited_for() -> void:
	add_child(place)
	place.start_drawing()
	var steps: int = 0
	while not place.is_ready_round(Vector3.ZERO) and steps < ENOUGH_STEPS:
		place._step()
		steps += 1
	var first_sight: float = place.settings.first_sight()
	var later: int = 0
	for block: PlaceView in place.blocks():
		if place._away(block) > first_sight:
			later += 1 if not block.is_near_there() else 0
		else:
			assert_true(block.is_near_there() or block.is_far_there())
			assert_true(block.is_near_there() or not place._looks_near(block), "in full")
	assert_gt(later, 0, "what is far off comes afterwards")
	assert_false(place.is_ready_round(Vector3(COLUMNS, 0.0, ROWS) * SIDE), "and is told so")


func test_a_small_one_is_a_single_block_or_two() -> void:
	place.arrangement.entries.resize(2)
	add_child(place)
	place.start_drawing()
	assert_lte(place.blocks().size(), 2)


func test_nothing_to_put_down_is_ready_at_once() -> void:
	place.arrangement = SceneryArrangement.new()
	add_child(place)
	place.start_drawing()
	assert_true(place.is_ready_round(Vector3.ZERO))


func _rows_of_blocks() -> SceneryArrangement:
	var made: SceneryArrangement = SceneryArrangement.new()
	for index: int in COLUMNS * ROWS:
		var entry: SceneryEntry = SceneryEntry.new()
		entry.kind = SceneryKit.BOX
		entry.at = Vector3(index % COLUMNS, 0.0, index / COLUMNS) * SIDE
		entry.size = Vector3(2.0, HIGH, 2.0)
		made.entries.append(entry)
	return made


## Whether something stands on `at`.
func _blocks_a_ray(at: Vector3) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		at + Vector3(-5.0, HIGH * 0.5, 0.0), at + Vector3(5.0, HIGH * 0.5, 0.0), 1
	)
	return not get_viewport().world_3d.direct_space_state.intersect_ray(query).is_empty()
