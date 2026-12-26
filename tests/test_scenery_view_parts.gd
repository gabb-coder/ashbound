extends GutTest
## What the drawn scenery is put together from: what is worked out round the
## eye, sheets of instances whose room stays, plain meshes for afar, and the
## first sight of every material.

const SETTINGS: SceneryViewSettings = preload(
	"res://src/world/scenery/view/default_scenery_view.tres"
)
const SIDE: float = 10.0
const EACH: int = ScatterKit.FLOATS_EACH


func test_squares_are_made_nearest_first_and_let_go_far_behind() -> void:
	var made: Array[Vector2i] = []
	var round_eye: RoundTheEye = RoundTheEye.new(SIDE, func(square: Vector2i) -> Variant:
		made.append(square)
		return square)
	round_eye.reach = 60.0
	var eye: Vector2 = Vector2(5.0, 5.0)
	assert_false(round_eye.is_there(eye, 30.0))
	while round_eye.step(eye, 30.0):
		pass
	assert_true(round_eye.is_there(eye, 30.0))
	assert_eq(made[0], Vector2i.ZERO)
	var before: float = 0.0
	for square: Vector2i in made:
		var away: float = RoundTheEye.nearest(round_eye.area_of(square), eye)
		assert_gte(away, before - 0.001)
		assert_lte(away, 30.0, "no more than was asked for")
		before = away
	var count: int = made.size()
	while round_eye.step(eye + Vector2(3.0, 0.0), 30.0):
		pass
	assert_between(made.size(), count, count + 10, "only what is new")
	while round_eye.step(eye + Vector2(500.0, 0.0), 30.0):
		pass
	assert_eq(round_eye.between(eye, 0.0, 60.0).size(), 0)


## Those further off come larger square by larger square, though none of the near
## ones waits for that, and whoever asks is never told too much.
func test_squares_far_off_come_together() -> void:
	var made: Array[Vector2i] = []
	var round_eye: RoundTheEye = RoundTheEye.new(SIDE, func(square: Vector2i) -> Variant:
		made.append(square)
		return square)
	round_eye.reach = 200.0
	round_eye.together = 35.0
	round_eye.together_from = 60.0
	round_eye.together_to = 150.0
	var eye: Vector2 = Vector2(5.0, 5.0)
	var larger: Rect2 = Rect2(Vector2(70.0, 35.0), Vector2.ONE * 35.0)
	var away: float = RoundTheEye.nearest(larger, eye)
	while round_eye.step(eye, away):
		pass
	for x: int in 20:
		for z: int in 20:
			var area: Rect2 = round_eye.area_of(Vector2i(x, z))
			if larger.intersects(area):
				assert_has(made, Vector2i(x, z), "all of the larger one")
			if RoundTheEye.nearest(area, eye) <= away:
				assert_has(made, Vector2i(x, z), "and all that is as near")
	var is_past: bool = false
	for square: Vector2i in made:
		var is_near: bool = RoundTheEye.nearest(round_eye.area_of(square), eye) < 60.0
		assert_false(is_near and is_past, "the near ones first")
		is_past = is_past or not is_near


func test_a_square_that_takes_several_steps_is_asked_until_it_is_done() -> void:
	var left: Array[int] = [3]
	var round_eye: RoundTheEye = RoundTheEye.new(SIDE, func(_square: Vector2i) -> Variant:
		left[0] -= 1
		return null if left[0] > 0 else true)
	round_eye.reach = 5.0
	var eye: Vector2 = Vector2(5.0, 5.0)
	for step: int in 3:
		assert_true(round_eye.step(eye, 1.0))
		assert_false(round_eye.is_there(eye, 1.0))
	round_eye.step(eye, 1.0)
	assert_true(round_eye.is_there(eye, 1.0))
	assert_eq(round_eye.count(), 1)


func test_the_sheets_of_a_ring_hold_each_instance_once_and_keep_their_room() -> void:
	var tile: ScatterTile = ScatterTile.new(_strewn(400, 80.0), Rect2(0.0, 0.0, 80.0, 80.0))
	assert_eq(tile.count(), 400)
	var between: Vector2 = Vector2(10.0, 30.0)
	var ring: ScatterRing = autofree(ScatterRing.new(
		SceneryBlocks.mesh(), SceneryMaterials.of(SceneryMaterials.ROCK), between, 5.0,
		AABB(Vector3.ZERO, Vector3.ONE), false, true, SETTINGS
	))
	ring.figures = [&"stone_flat"]
	ring.lists = RoundTheEye.new(80.0, func(square: Vector2i) -> Variant:
		return {&"stone_flat": tile} if square == Vector2i.ZERO else {})
	ring.lists.reach = 200.0
	var rooms: Array[int] = []
	for eye: Vector2 in [Vector2(40.0, 40.0), Vector2(20.0, 60.0), Vector2(70.0, 70.0)]:
		while ring.lists.step(eye, ring.reach()):
			pass
		assert_true(ring.is_due(eye))
		var shown: Array[MultiMesh] = _shown_by(ring)
		while ring.is_due(eye):
			assert_eq(_shown_by(ring), shown, "what was drawn stays till all of it is there")
			ring.gather(eye)
		var seen: Dictionary[Vector2, bool] = {}
		var room: int = 0
		for sheet: ScatterSheet in ring.sheets():
			# There are two fillings to a sheet, drawn by turns.
			room += sheet.multimesh.instance_count + sheet._next.instance_count
			for index: int in sheet.shown():
				var foot: Vector2 = Vector2(
					sheet._floats[index * EACH + 3], sheet._floats[index * EACH + 11]
				)
				assert_false(seen.has(foot))
				seen[foot] = true
				var away: float = foot.distance_to(eye)
				assert_between(away, between.x - ring.slack, between.y + ring.slack)
		for at: int in range(0, tile.floats.size(), EACH):
			var foot: Vector2 = Vector2(tile.floats[at + 3], tile.floats[at + 11])
			if foot.distance_to(eye) >= between.x and foot.distance_to(eye) < between.y:
				assert_true(seen.has(foot), "%s from %s" % [foot, eye])
		assert_true(rooms.is_empty() or room >= rooms.back(), "room is never given back")
		rooms.append(room)


func _shown_by(ring: ScatterRing) -> Array[MultiMesh]:
	var found: Array[MultiMesh] = []
	for sheet: ScatterSheet in ring.sheets():
		found.append(sheet.multimesh)
	return found


func test_thinning_keeps_the_same_ones() -> void:
	var area: Rect2 = Rect2(0.0, 0.0, 80.0, 80.0)
	var all: PackedFloat32Array = _strewn(200, 80.0)
	var some: ScatterTile = ScatterTile.new(all, area, 0.4)
	assert_between(some.count(), 50, 110)
	for at: int in range(0, some.floats.size(), EACH):
		assert_lte(some.floats[at + ScatterTile.OWN_NUMBER], 0.4)


func test_the_plain_mesh_has_what_shows_most_and_no_more_than_it_may() -> void:
	var pieces: Array[SceneryPiece] = []
	for index: int in 50:
		var size: Vector3 = Vector3(1.0, 0.5, 1.0) if index != 40 else Vector3(6.0, 8.0, 6.0)
		var at: Transform3D = Transform3D(Basis.IDENTITY, Vector3(index * 3.0, 0.0, 0.0))
		pieces.append(SceneryPiece.make(SceneryKit.BOX, at, size))
	var join: FarJoin = FarJoin.new(pieces, 100)
	var steps: int = 1
	while not join.step():
		steps += 1
	assert_lt(steps, 30, "it stops when it has enough")
	assert_between(ScatterSheet.triangles_of(join.mesh()), 90, 112)
	assert_almost_eq(join.mesh().get_aabb().end.y, 8.0, 0.1, "the high one is in it")


func test_no_pieces_are_no_mesh() -> void:
	var join: FarJoin = FarJoin.new([], 100)
	assert_true(join.step())
	assert_null(join.mesh())


func test_every_material_is_seen_before_the_world_is_and_then_no_more() -> void:
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	var warm_up: SceneryWarmUp = add_child_autofree(SceneryWarmUp.new(SETTINGS))
	var count: int = 1
	while not warm_up.step():
		count += 1
	assert_eq(count, SceneryMaterials.ids().size())
	var shown: Dictionary[Material, int] = {}
	for figure: GeometryInstance3D in warm_up.find_children("*", "GeometryInstance3D", true, false):
		shown[figure.material_override] = shown.get(figure.material_override, 0) + 1
	for id: StringName in SceneryMaterials.ids():
		assert_eq(shown.get(SceneryMaterials.of(id), 0), 4, "%s: one, many, by a lamp" % id)
	for frame: int in SETTINGS.warm_frames:
		assert_false(warm_up.is_done())
		warm_up.show_to(camera)
	warm_up.show_to(camera)
	assert_true(warm_up.is_done())
	assert_eq(warm_up.get_child_count(), 0)


func _strewn(count: int, side: float) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var floats: PackedFloat32Array = PackedFloat32Array()
	for index: int in count:
		floats.append_array([
			1.0, 0.0, 0.0, rng.randf() * side, 0.0, 1.0, 0.0, 0.0,
			0.0, 0.0, 1.0, rng.randf() * side, 1.0, 1.0, 1.0, 1.0,
			0.0, rng.randf(), 0.0, 0.0,
		])
	return floats
