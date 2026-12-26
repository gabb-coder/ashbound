extends GutTest
## What is left out of drawn scenery with distance, and that nothing of it is
## missed: plants that have thinned out, the slighter boxes of small places and
## of places afar, twigs on the skyline.

const SETTINGS: SceneryViewSettings = preload(
	"res://src/world/scenery/view/default_scenery_view.tres"
)
const SIDE: float = 64.0
const EACH: int = ScatterKit.FLOATS_EACH
const BETWEEN: Vector2 = Vector2(10.0, 80.0)
## Where in an instance the height of its whole is (ScatterKit).
const WHOLE: int = 19
const SHRINK: float = 3.0
const SEEDS: int = 5


func test_every_figure_shrinks_away_where_it_ends_and_nowhere_before() -> void:
	for in_browser: bool in [false, true]:
		var rings: ScatterRings = autofree(ScatterRings.new(SETTINGS, in_browser))
		for figure: StringName in ScatterKit.figures():
			rings.add_figures([figure], ScatterKit.look(figure, in_browser))
		for figure: StringName in ScatterKit.figures():
			for casts: bool in [false, true]:
				var own: Array = rings.rings().filter(func(ring: ScatterRing) -> bool:
					return ring.figures.has(figure) and _casts(ring) == casts)
				own.sort_custom(func(a: ScatterRing, b: ScatterRing) -> bool: return a.to < b.to)
				var before: float = 0.0
				for ring: ScatterRing in own:
					assert_almost_eq(ring.from, before, 0.01, "%s: no gap, none twice" % figure)
					before = ring.to
					var says: String = "%s to %.0f m" % [figure, ring.to]
					assert_eq(_shrink(ring) > 0.0, ring == own.back(), says)


func test_plants_that_have_thinned_out_are_not_handed_to_the_card() -> void:
	var ring: ScatterRing = autofree(ScatterRing.new(
		SceneryBlocks.mesh(), SceneryMaterials.of(SceneryMaterials.PLANTS), BETWEEN, SHRINK,
		AABB(Vector3.ZERO, Vector3.ONE), false, true, SETTINGS
	))
	assert_between(ring.thins_from, SETTINGS.dense_to / BETWEEN.y, 0.99)
	var tile: ScatterTile = ScatterTile.new(_strewn(3000), Rect2(0.0, 0.0, SIDE, SIDE))
	var made_for: Vector2 = Vector2(-20.0, 30.0)
	tile.hand_out(ring, made_for, ring.from - ring.slack, ring.reach())
	var given: Dictionary[Vector2, bool] = {}
	for sheet: ScatterSheet in ring.sheets():
		for at: int in range(0, sheet._floats.size(), EACH):
			given[Vector2(sheet._floats[at + 3], sheet._floats[at + 11])] = true
	# Wherever the eye may be before it is gathered anew.
	var needed: int = 0
	var within: int = 0
	for at: int in range(0, tile.floats.size(), EACH):
		var foot: Vector2 = Vector2(tile.floats[at + 3], tile.floats[at + 11])
		within += 1 if foot.distance_to(made_for) < ring.reach() else 0
		var ends: float = ring.to * lerpf(ring.thins_from, 1.0, tile.floats[at + 17])
		for turn: int in 8:
			var eye: Vector2 = made_for + Vector2.from_angle(turn * TAU / 8.0) * ring.slack
			var away: float = foot.distance_to(eye)
			if away >= ring.from and away < ends and foot.distance_to(made_for) < ring.reach():
				needed += 1
				if not given.has(foot):
					fail_test("%s is missing from %s" % [foot, eye])
					return
	assert_gt(needed, 0)
	assert_lt(given.size(), within * 0.95, "and some are left out")


func test_a_small_place_is_fewer_blocks_further_off_and_as_high() -> void:
	for kind: StringName in SceneryRecipes.OUTLYING_KINDS:
		var nearer: int = 0
		var further: int = 0
		for from_seed: int in SEEDS:
			var site: ScenerySite = ScenerySite.new()
			site.kind = kind
			site.from_seed = from_seed
			var blocks: SceneryBlocks = SceneryBlocks.new([site], SETTINGS)
			while not blocks.step():
				pass
			nearer += blocks.floats.size()
			further += blocks.further.size()
			assert_almost_eq(_top(blocks.further), _top(blocks.floats), 0.6, kind)
		assert_lte(further, nearer, kind)
		assert_gt(further, 0, kind)


## Each by itself, the rows of a wall would come apart while it sinks.
func test_all_blocks_of_a_small_place_go_into_the_ground_together() -> void:
	for kind: StringName in SceneryRecipes.OUTLYING_KINDS:
		var site: ScenerySite = ScenerySite.new()
		site.kind = kind
		site.from_seed = 5
		var blocks: SceneryBlocks = SceneryBlocks.new([site], SETTINGS)
		while not blocks.step():
			pass
		var deep: float = blocks.floats[WHOLE]
		assert_gte(deep, _top(blocks.floats) - 0.01, "%s: none of it is left standing" % kind)
		for some: PackedFloat32Array in [blocks.floats, blocks.further]:
			for at: int in range(WHOLE, some.size(), EACH):
				if some[at] != deep:
					fail_test("%s: %f m and %f m" % [kind, some[at], deep])
					return


func test_a_place_very_far_off_is_a_few_shapes_as_high() -> void:
	var site: ScenerySite = ScenerySite.new()
	site.kind = &"hamlet"
	site.from_seed = 3
	var join: FarJoin = FarJoin.new(site.pieces(), 300, SETTINGS.coarse_triangles)
	while not join.step():
		pass
	var whole: Array = join.surface(Basis.IDENTITY)
	var coarse: Array = join.coarse_surface(whole)
	var count: int = coarse[Mesh.ARRAY_INDEX].size() / 3
	assert_between(count, SETTINGS.coarse_triangles, SETTINGS.coarse_triangles + 60)
	assert_lt(count, whole[Mesh.ARRAY_INDEX].size() / 3)
	var corners: int = coarse[Mesh.ARRAY_VERTEX].size()
	for index: int in coarse[Mesh.ARRAY_INDEX]:
		assert_lt(index, corners)
	var made: ArrayMesh = FarJoin.mesh_of(coarse)
	assert_almost_eq(made.get_aabb().end.y, join.mesh().get_aabb().end.y, 1.0, "as high")
	assert_eq(FarJoin.new([], 300, 100).coarse_surface(whole), whole, "all of a slight one")


func _casts(ring: ScatterRing) -> bool:
	return ring.sheets()[0].cast_shadow == ScatterRing.SHADOWS_ONLY


func _shrink(ring: ScatterRing) -> float:
	var look: ShaderMaterial = ring.sheets()[0].material_override
	return look.get_shader_parameter(ScatterRing.SHRINK)


## The highest top of blocks 1 m high along their own y.
func _top(floats: PackedFloat32Array) -> float:
	var top: float = -INF
	for at: int in range(0, floats.size(), EACH):
		top = maxf(top, floats[at + 7] + floats[at + 5])
	return top


func _strewn(count: int) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var floats: PackedFloat32Array = PackedFloat32Array()
	for index: int in count:
		floats.append_array([
			1.0, 0.0, 0.0, rng.randf() * SIDE, 0.0, 1.0, 0.0, 0.0,
			0.0, 0.0, 1.0, rng.randf() * SIDE, 1.0, 1.0, 1.0, 1.0,
			0.0, rng.randf(), 0.0, 0.0,
		])
	return floats
