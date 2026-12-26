extends StreamingCase
## The drawn ground: the same as the solid one, wherever the floating origin
## is, never missing where a traveller looks, and made in the time it is given.

const TICK: float = 1.0 / 60.0
## Faster than anyone runs, m/s.
const FAST: float = 12.0

var view: TerrainView
var camera: Camera3D


func before_each() -> void:
	super()
	camera = Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()


func after_each() -> void:
	if is_instance_valid(view):
		view.free()
	view = null
	super()


func test_the_drawn_ground_is_the_solid_ground() -> void:
	_look_from(on_ground(FAR))
	_draw_all()
	settle()
	var checked: int = 0
	for key: Vector3i in view._drawn:
		if key.z == 0 and manager.has_chunk(_chunk_under(key)):
			_assert_lies_on_solid(key)
			checked += 1
	assert_gt(checked, 8, "small tiles over solid ground")


func test_drawn_and_solid_ground_move_together_with_the_origin() -> void:
	_look_from(on_ground(FAR))
	_draw_all()
	settle()
	assert_true(WorldOrigin.update_origin(camera.global_position), "far enough to shift")
	var checked: int = 0
	for key: Vector3i in view._drawn:
		if key.z == 0 and manager.has_chunk(_chunk_under(key)):
			_assert_lies_on_solid(key)
			checked += 1
	assert_gt(checked, 8)
	# Ground made from here on lies right too.
	var shifted: Vector3 = on_ground(FAR + Vector2i(4, 0))
	_look_from(shifted)
	_draw_all()
	settle()
	for key: Vector3i in view._drawn:
		_assert_is_ground(key)
		var corner: Vector2 = view._tree.area_of(key).position
		var floats: PackedFloat32Array = view._tiles[key].floats
		assert_eq(Vector2(floats[3], floats[11]), corner, "what is drawn is canonical")
	for part: Node3D in [view, view._drawing.sheets()[0], view._shade]:
		assert_eq(WorldOrigin.to_world(part.global_position), Vector3.ZERO, "and stands so")


func test_a_traveller_never_outruns_the_drawn_ground() -> void:
	var at: Vector3 = on_ground(Vector2i(6, 0))
	_look_from(at)
	_draw_all()
	for frame: int in 600:
		at.x += FAST * TICK
		camera.global_position = WorldOrigin.to_local(at)
		manager._process(TICK)
		view._process(TICK)
		if not view.is_ready_round(at):
			fail_test("ground missing after %.1f m" % (frame * FAST * TICK))
			return
	pass_test("all there")


func test_ground_is_ready_once_all_but_the_far_haze_is_there() -> void:
	var at: Vector3 = on_ground(FAR)
	_look_from(at)
	assert_false(view.is_ready_round(at), "nothing looked at yet")
	view._process(TICK)
	assert_false(view.is_ready_round(at), "begun")
	_draw_all()
	assert_true(view.is_ready_round(at))
	assert_false(view.is_ready_round(at + Vector3(500, 0, 0)), "elsewhere")


func test_another_seed_starts_over() -> void:
	_look_from(on_ground(FAR))
	_draw_all()
	GameState.ground_seed = SEED + 1
	EventBus.ground_seed_changed.emit(SEED + 1)
	manager._process(TICK)
	view._process(TICK)
	assert_lt(view.tile_count(), 100, "nothing of the old ground is kept")
	_draw_all()
	for key: Vector3i in view._drawn:
		_assert_is_ground(key)


func test_what_is_drawn_with_is_used_again() -> void:
	_look_from(on_ground(FAR))
	_draw_all()
	var before: int = _sheet_count()
	for step: int in 6:
		_look_from(on_ground(FAR + Vector2i(step * 8, 0)))
		_draw_all()
	assert_lt(_sheet_count(), before * 2)
	assert_eq(view._heights.texture.get_layers(), GroundHeights.LAYERS, "no more room was made")
	var slots: Dictionary[int, bool] = {}
	for tile: TerrainTile in view._tiles.values():
		slots[tile.slot] = true
	assert_eq(slots.size(), view.tile_count(), "each tile has heights of its own")


func _sheet_count() -> int:
	return view._drawing.get_child_count() + view._drawing._spare.size() + view._shade.get_child_count()


## All ground that the camera may see is there, as one draw but for what is worn.
func test_all_that_is_drawn_is_in_few_sheets() -> void:
	_look_from(on_ground(FAR))
	_draw_all()
	view._drawing.follow_camera()
	var worn: int = view._drawn.filter(func(key) -> bool: return view._drawing._worn_sheets.has(key)).size()
	assert_eq(view._drawing.sheets().size(), 1 + worn)
	assert_between(view._drawing.sheets()[0].count(), 60, (view._drawn.size() - worn) * 3 / 4)
	manager.is_covered = true
	view._drawing.follow_camera()
	assert_eq(view._drawing.sheets()[0].count(), view._drawn.size() - worn, "all round, unseen")
	manager.is_covered = false


## With a sun only what turns away from it is drawn into the shadow maps, and
## everything until that is known.
func test_little_of_the_ground_casts_shadows() -> void:
	_look_from(on_ground(FAR))
	_draw_all()
	var all: int = _shading_parts()
	assert_eq(all, view._drawn.size() * 16, "without a sun there is no telling")
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.add_to_group(GroundShade.SUN_GROUP)
	sun.rotation_degrees = Vector3(-11.5, 146.0, 0.0)
	sun.directional_shadow_max_distance = 250.0
	add_child_autofree(sun)
	view._process(TICK)
	assert_eq(_shading_parts(), all, "nor at once")
	_draw_all()
	assert_between(_shading_parts(), 1, all / 2)
	_assert_no_shade_is_missing(sun.global_basis.z)
	sun.rotation_degrees.x = -89.0
	_draw_all()
	assert_eq(_shading_parts(), 0, "nothing under a high one")


## From wherever shadows are seen, the way to the sun meets no hill whose tile
## casts nothing.
func _assert_no_shade_is_missing(to_sun: Vector3) -> void:
	var casting: Dictionary[TerrainTile, bool] = {}
	for key: Vector3i in view._drawn:
		var tile: TerrainTile = view._tiles[key]
		var told: int = (tile.get_instance_id() << GroundShade.TOLD_BITS) ^ tile.shading
		if view._shade._shown.values().any(func(shown: PackedInt64Array) -> bool: return shown.has(told)):
			casting[tile] = true
	assert_lt(casting.size(), view._drawn.size() / 2)
	var eye: Vector3 = on_ground(FAR)
	var shaded: int = 0
	var flat: Vector3 = to_sun / Vector2(to_sun.x, to_sun.z).length()
	for turn: int in 40:
		for away: float in [20.0, 120.0, 250.0, 400.0]:
			var at: Vector3 = eye + Vector3(sin(turn * TAU / 40.0), 0.0, cos(turn * TAU / 40.0)) * away
			at.y = manager.ground_height(at) + 0.6
			for metres: int in range(6, 1200, 6):
				var ray: Vector3 = at + flat * metres
				if manager.ground_height(ray) < ray.y + 0.6:
					continue
				shaded += 1
				if not _is_cast_by(casting, ray, flat):
					fail_test("nothing shades %s, hill at %s" % [at, ray])
					return
				break
	gut.p("%d places in the shade, %d of %d tiles cast" % [shaded, casting.size(), view._drawn.size()])


func _is_cast_by(casting: Dictionary[TerrainTile, bool], at: Vector3, way: Vector3) -> bool:
	# Back to where it went in.
	while manager.ground_height(at) > at.y:
		at -= way * 0.5
	return casting.keys().any(func(tile: TerrainTile) -> bool:
		return tile.area.grow(1.0).has_point(Vector2(at.x, at.z)))


func _shading_parts() -> int:
	return view._shade.sheets().reduce(
		func(sum: int, sheet: GroundSheet) -> int: return sum + sheet.count(), 0
	)


func test_what_is_culled_by_is_as_high_as_the_ground() -> void:
	_look_from(on_ground(FAR))
	_draw_all()
	var ground: TerrainGenerator = GroundFixtures.ground(SEED)
	for key: Vector3i in view._drawn:
		var box: AABB = view._tiles[key].box
		var area: Rect2 = view._tree.area_of(key)
		assert_eq(Vector2(box.size.x, box.size.z), area.size)
		for part: Vector2 in [Vector2(0.5, 0.5), Vector2.ZERO, Vector2.ONE, Vector2(0.25, 0.75)]:
			var at: Vector2 = area.position + area.size * part
			var height: float = ground.ground_height(at.x, at.y)
			if not is_equal_approx(clampf(height, box.position.y, box.end.y), height):
				fail_test("%s: %f outside %s" % [key, height, box])
	pass_test("all inside")


## Ground tiles and the ground under the arena are one surface, so their ash
## must look the same.
func test_the_ash_is_that_of_the_level() -> void:
	var sandbox: Node = load("res://src/world/sandbox.tscn").instantiate()
	var level: ShaderMaterial = sandbox.get_node("Ground").material
	var open: ShaderMaterial = load("res://src/world/terrain_ground.tres")
	var shared: int = 0
	for uniform: Dictionary in level.shader.get_shader_uniform_list():
		var name_: StringName = uniform["name"]
		if open.shader.get_shader_uniform_list().any(func(other): return other["name"] == name_):
			assert_eq(open.get_shader_parameter(name_), level.get_shader_parameter(name_), name_)
			shared += 1
	assert_gt(shared, 10)
	sandbox.free()


func test_rock_starts_where_the_ground_says() -> void:
	_look_from(on_ground(FAR))
	view._process(TICK)
	var facing: Vector2 = view._look.get_shader_parameter(TerrainView.ROCK_FACING)
	var terrain: TerrainSettings = manager.terrain
	for slope: float in range(0, 60, 3):
		var normal: Vector3 = Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(slope))
		var in_shader: float = 1.0 - smoothstep(facing.x, facing.y, normal.y)
		assert_almost_eq(in_shader, manager.generator.rock_share(normal), 0.001, "%d deg" % slope)
	assert_lt(facing.x, facing.y, str(terrain.rock_slope_full))


func test_levelled_ground_has_no_cracks_and_free_roam_has_them_all() -> void:
	_look_from(on_ground(FAR))
	view._process(TICK)
	assert_eq(view._look.get_shader_parameter(TerrainView.LEVELLED_COUNT), 0, "free roam")
	assert_eq(_cracking(Vector2(-620, -600)), 1.0)
	GameState.enter_world(GameState.WorldKind.STORY, manager.story_sites.world_seed)
	manager._process(TICK)
	view._process(TICK)
	assert_eq(_cracking(Vector2(-620, -600)), 0.0, "the middle of the farm")
	assert_eq(_cracking(Vector2(-581, -600)), 0.0, "its last level metre")
	assert_between(_cracking(Vector2(-567, -600)), 0.01, 0.99, "where it goes over into the hill")
	assert_eq(_cracking(Vector2(-545, -605)), 1.0, "the last man's ledge")
	assert_eq(_cracking(Vector2(-125, -934)), 0.0, "the far end of a cutting")
	GameState.enter_world(GameState.WorldKind.FREE, SEED)


## The level's ground stands beside the tiles and is worn by the same ways, also
## under the copy that the story lays over it; another world has others.
func test_the_level_and_its_tiles_are_told_of_the_worlds_ways() -> void:
	var level: CSGBox3D = CSGBox3D.new()
	level.add_to_group(TerrainView.LEVEL_GROUND)
	level.material = ShaderMaterial.new()
	level.material_override = ShaderMaterial.new()
	add_child_autofree(level)
	_look_from(on_ground(Vector2i(0, -4)))
	_draw_all()
	var in_yard: PackedVector4Array = level.material.get_shader_parameter(WornGround.PIECES)
	assert_gt(level.material.get_shader_parameter(WornGround.COUNT), 10)
	assert_eq(level.material_override.get_shader_parameter(WornGround.PIECES), in_yard)
	for key: Vector3i in view._tiles:
		var here: int = view._worn.touching(view._tree.area_of(key)).pieces.size()
		var told: Variant = view._drawing.look_of(key).get_shader_parameter(WornGround.COUNT)
		if here != (0 if told == null else int(told)):
			fail_test("%s: %s of %d" % [key, told, here])
	var free: PackedVector4Array = view._worn.pieces
	GameState.enter_world(GameState.WorldKind.STORY, manager.story_sites.world_seed)
	manager._process(TICK)
	view._process(TICK)
	assert_ne(view._worn.pieces, free)
	assert_lt(view._worn.distance_to(-178.0, -302.0), 1.0, "the track into the valley")
	assert_ne(level.material.get_shader_parameter(WornGround.PIECES), in_yard)
	GameState.enter_world(GameState.WorldKind.FREE, SEED)


## The same sum as cracking_at() in terrain_tile.gdshader, with its uniforms.
func _cracking(at: Vector2) -> float:
	var places: PackedVector4Array = view._look.get_shader_parameter(TerrainView.LEVELLED_PLACES)
	var reach: PackedVector2Array = view._look.get_shader_parameter(TerrainView.LEVELLED_REACH)
	var share: float = 1.0
	for i: int in view._look.get_shader_parameter(TerrainView.LEVELLED_COUNT):
		var off: Vector2 = at - Vector2(places[i].x, places[i].y)
		var run: Vector2 = Vector2(places[i].z, places[i].w)
		var along: float = clampf(off.dot(run) / maxf(run.dot(run), 1.0), 0.0, 1.0)
		share = minf(share, smoothstep(reach[i].x, reach[i].y, (off - along * run).length()))
	return share


func _look_from(canonical: Vector3) -> void:
	if manager == null:
		stream()
		view = TerrainView.new()
		add_child(view)
		view.set_process(true)
	GameState.set_player_position(LOCAL, canonical)
	camera.global_position = WorldOrigin.to_local(canonical + Vector3.UP * 1.7)


func _draw_all() -> void:
	for frame: int in ENOUGH_FRAMES:
		manager.is_covered = true
		manager._process(TICK)
		view._process(TICK)
		if view._missing.is_empty() and not view._has_news and view._shade.is_done():
			manager.is_covered = false
			return
	fail_test("the ground was never drawn")


## Each vertex of a small tile, as the shader places it, against the body
## that is hit there.
func _assert_lies_on_solid(key: Vector3i) -> void:
	var tile: TerrainTile = view._tiles[key]
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	for z: int in range(1, TerrainTile.QUADS, 6):
		for x: int in range(1, TerrainTile.QUADS, 6):
			var row: int = z + TerrainTile.BORDER
			var drawn_height: float = tile.heights[row * TerrainTile.SIDE + x + TerrainTile.BORDER]
			var corner: Vector2 = tile.area.position + Vector2(x, z) * tile.spacing
			var at: Vector3 = view.global_transform * Vector3(corner.x, drawn_height, corner.y)
			var ray := PhysicsRayQueryParameters3D.create(
				at + Vector3.UP * 5.0, at + Vector3.DOWN * 5.0, PhysicsLayers.WORLD
			)
			var hit: Dictionary = space.intersect_ray(ray)
			if hit.is_empty() or absf(hit["position"].y - at.y) > 0.01:
				fail_test("%s: drawn at %s, solid %s" % [key, at, hit.get("position")])
				return
	pass_test("%s fits" % key)


## The tile was given the heights of the ground it covers. The headless
## renderer does not keep what a texture is updated to, so this goes by the
## tile's box.
func _assert_is_ground(key: Vector3i) -> void:
	var ground: TerrainGenerator = GroundFixtures.ground(GameState.ground_seed)
	var job: HeightJob = TerrainTile.plan(ground, view._tree.area_of(key))
	job.finish()
	var highest: float = Array(job.get_heights()).max()
	assert_almost_eq(view._tiles[key].box.end.y, highest, 0.001, str(key))


func _chunk_under(key: Vector3i) -> Vector2i:
	var middle: Vector2 = view._tree.area_of(key).get_center()
	return TerrainSettings.chunk_at(middle.x, middle.y)
