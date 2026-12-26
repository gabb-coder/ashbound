extends GutTest
## Whatever can be named in the scenery can be had by that name: modules,
## kinds of place, figures of the scatter, materials. And each world is filled
## by its own layout.

const SEED: int = 4871
const ANOTHER_SEED: int = 77

var rules: SceneryRules = load("res://src/world/scenery/default_scenery_rules.tres")

var _seed_before: int = GameState.ground_seed


func after_each() -> void:
	GameState.world_kind = GameState.WorldKind.FREE
	GameState.ground_seed = _seed_before


func test_every_kind_of_place_can_be_made_and_says_where_it_is_solid() -> void:
	var kinds: Array[StringName] = SceneryRecipes.kinds()
	assert_eq(SceneryRecipes.HILL_KINDS.size(), 24)
	for kind: StringName in kinds:
		assert_eq(kinds.count(kind), 1, "%s is listed once" % kind)
		assert_false(SceneryKit.has(kind), "%s is no module" % kind)
		var pieces: Array[SceneryPiece] = SceneryRecipes.make(kind, 1)
		assert_gt(pieces.size(), 0, kind)
		for piece: SceneryPiece in pieces:
			assert_true(SceneryKit.has(piece.module), "%s of %s" % [piece.module, kind])
			for solid: ScenerySolid in SceneryKit.solids(piece):
				assert_not_null(solid.surface, kind)
			for id: StringName in SceneryKit.arrays(piece):
				assert_has(SceneryMaterials.ids(), id)


func test_every_place_of_the_open_land_fits_its_square() -> void:
	for rule: SceneryKindRule in rules.kinds:
		assert_has(SceneryRecipes.HILL_KINDS, rule.kind)
		assert_lte(SceneryRecipes.radius(rule.kind), rules.site_radius, rule.kind)
	assert_eq(rules.kinds.size(), SceneryRecipes.HILL_KINDS.size())
	for kind: StringName in rules.small_kinds:
		assert_has(SceneryRecipes.SMALL_KINDS, kind)


func test_every_figure_of_the_scatter_has_a_look_and_no_half_height() -> void:
	for layer: StringName in ScatterKit.layers():
		for figure: StringName in ScatterKit.figures(layer):
			assert_eq(ScatterKit.layer_of(figure), layer)
			assert_not_null(ScatterKit.look(figure, false).near, figure)
			assert_has(SceneryMaterials.ids(), ScatterKit.look(figure, true).material)
			for size: int in range(1, ScatterKit.SIZES + 1):
				var solids: Array[ScenerySolid] = ScatterKit.solids(figure, size)
				if ScatterKit.DRAWN_ONLY.has(layer):
					assert_eq(solids.size(), 0, figure)
					if ScatterKit.PLANTS.has(figure):
						continue
					var height: float = ScatterKit.look(figure, false).near.get_aabb().end.y
					assert_lte(height * ScatterKit.scale_of(figure, size), 0.3001, figure)
				for solid: ScenerySolid in solids:
					assert_gte(solid.at.origin.y + solid.half.y, ScatterKit.LEAST_SOLID, figure)
	for rule: SceneryScatterRule in rules.scatter:
		var layer: StringName = ScatterKit.layer_of(rule.figures[0])
		assert_ne(layer, &"")
		for figure: StringName in rule.figures:
			assert_eq(ScatterKit.layer_of(figure), layer, "one rule, one layer")


func test_every_material_is_there_with_its_photos() -> void:
	for id: StringName in SceneryMaterials.ids():
		var material: ShaderMaterial = SceneryMaterials.of(id)
		assert_not_null(material, id)
		if id == SceneryMaterials.PLANTS:
			assert_not_null(material.get_shader_parameter(&"plants"), "one painted picture")
			continue
		var photos: Array[StringName] = [&"surface_albedo", &"surface_normal", &"surface_rough"]
		if id == SceneryMaterials.FAR:
			photos[2] = &"streak_photo"
		elif id == SceneryMaterials.LOOSE_STONE:
			photos.resize(2)
		for photo: StringName in photos:
			assert_not_null(material.get_shader_parameter(photo), "%s of %s" % [photo, id])


func test_each_world_is_filled_by_its_own_layout() -> void:
	var manager: ChunkManager = ChunkManager.new()
	manager.scenery_rules = rules
	GameState.ground_seed = SEED
	add_child_autofree(manager)
	assert_eq(manager.scenery.layout, rules.free_layout)
	GameState.world_kind = GameState.WorldKind.STORY
	assert_eq(manager.scenery.layout, rules.story_layout)
	assert_eq(manager.scenery.ground, manager.generator, "made for the ground there is")
	GameState.ground_seed = ANOTHER_SEED
	assert_eq(manager.scenery.layout, rules.free_layout, "the valley is only in its own world")


func test_the_ground_stays_bare_without_rules() -> void:
	var manager: ChunkManager = ChunkManager.new()
	add_child_autofree(manager)
	assert_null(manager.scenery)


func test_what_is_put_down_by_hand_is_solid_where_it_is_said_to_be() -> void:
	var entry: SceneryEntry = SceneryEntry.new()
	entry.kind = SceneryKit.BOX
	entry.at = Vector3(4.0, 0.0, -3.0)
	entry.size = Vector3(2.0, 1.0, 0.6)
	entry.yaw_deg = 90.0
	var place: SceneryPlace = SceneryPlace.new()
	place.arrangement = SceneryArrangement.new()
	place.arrangement.entries = [entry]
	add_child_autofree(place)
	await wait_physics_frames(2)
	var hit: Dictionary = WorldRay.cast(
		place.get_world_3d().direct_space_state, Vector3(4.0, 5.0, -3.9), Vector3(4.0, -5.0, -3.9)
	)
	assert_almost_eq(hit.get("position", Vector3.INF), Vector3(4.0, 1.0, -3.9), Vector3.ONE * 0.001)
	assert_eq(SurfaceMaterial.of(hit.get("collider")), SceneryKit.STONE)


func test_joined_pieces_keep_their_places_and_directions() -> void:
	var turned: Transform3D = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(10.0, 0.0, 0.0))
	var joined: SiteMesh = SiteMesh.new([
		SceneryPiece.make(SceneryKit.BOX, Transform3D.IDENTITY, Vector3(2.0, 1.0, 1.0)),
		SceneryPiece.make(SceneryKit.BOX, turned, Vector3(4.0, 2.0, 1.0)),
	])
	joined.finish()
	var mesh: ArrayMesh = joined.near_meshes()[SceneryMaterials.MASONRY]
	assert_eq(mesh.get_surface_count(), 1)
	assert_almost_eq(mesh.get_aabb().position, Vector3(-1.0, 0.0, -2.0), Vector3.ONE * 0.001)
	assert_almost_eq(mesh.get_aabb().end, Vector3(10.5, 2.0, 2.0), Vector3.ONE * 0.001)
	assert_eq(joined.far_mesh().get_surface_count(), 1)


func test_a_clear_place_is_told_from_what_lies_beside_it() -> void:
	var way: SceneryKeepClear = SceneryKeepClear.new()
	way.shape = SceneryKeepClear.Shape.WAY
	way.points = [Vector3.ZERO, Vector3(10.0, 0.0, 0.0), Vector3(10.0, 0.0, 10.0)]
	way.half = 2.0
	assert_true(way.touches(Vector2(5.0, 2.5), 1.0))
	assert_false(way.touches(Vector2(5.0, 3.5), 1.0))
	assert_true(way.touches(Vector2(11.0, 9.0), 0.0))
	var box: SceneryKeepClear = SceneryKeepClear.new()
	box.shape = SceneryKeepClear.Shape.BOX
	box.points = [Vector3(4.0, 0.0, 4.0), Vector3(-4.0, 0.0, -4.0)]
	box.half = 0.0
	assert_true(box.touches(Vector2(4.5, 0.0), 1.0))
	assert_false(box.touches(Vector2(4.8, 4.8), 1.0))
