extends GutTest
## A walking map baked beforehand for a place away from the arena (SiteNav,
## tools/story/bake_site_nav.gd), on the test farm: it is that of the farm as
## it is, it stands where the farm does whatever the origin, it is there at
## once, and it and another map side by side keep apart.

const MAP: SiteNav = preload("res://tests/support/test_farm_nav.res")
const SETTINGS: NavBakeSettings = preload("res://src/world/default_nav_bake.tres")
## Physics frames a prepared map may take to answer: half a second. It is 4
## on a machine with nothing else to do; the navigation server readies a map
## in a thread of its own, so a busy one takes longer (13 were seen).
const READY_IN: int = 30
## What putting it on its map may hold a frame up by, ms.
const HITCH_LIMIT: float = 8.0
## How far a corner of the map may be above or below the ground, m.
const OFF_GROUND: float = 0.35

var _baker: NavBaker


func before_each() -> void:
	WorldOrigin.reset()
	_baker = NavBaker.new()
	add_child_autofree(_baker)


func after_each() -> void:
	WorldOrigin.reset()


func test_the_map_is_that_of_the_farm_as_it_is_now() -> void:
	var farm: TestFarm = autofree(TestFarm.new())
	var land: TerrainGenerator = GroundFixtures.ground(TestFarm.SEED)
	assert_eq(MAP.ground_seed, TestFarm.SEED)
	assert_eq(MAP.origin, TestFarm.middle())
	var now: NavigationMeshSourceGeometryData3D = SiteNavBaking.gather(
		land, TestFarm.middle(), TestFarm.HALF, farm
	)
	assert_eq(NavSource.hash_of(now), MAP.source_hash, "bake tests/support/test_farm_nav.res again")
	(farm.get_child(0) as Node3D).position.x += 0.1
	var moved: NavigationMeshSourceGeometryData3D = SiteNavBaking.gather(
		land, TestFarm.middle(), TestFarm.HALF, farm
	)
	assert_ne(NavSource.hash_of(moved), MAP.source_hash, "a wall moved is another place")


func test_it_answers_at_once_where_the_farm_is() -> void:
	WorldOrigin.update_origin(TestFarm.middle())
	assert_lte(await _take(_baker), READY_IN, "physics frames")
	for offset: Vector2 in [Vector2.ZERO, Vector2(70, 70), Vector2(-60, -40), Vector2(5, 30)]:
		var asked: Vector3 = TestFarm.ground_at(offset)
		var point: Vector3 = _baker.closest_point(asked)
		assert_lt(Vector2(point.x - asked.x, point.z - asked.z).length(), 0.3, "%s" % offset)
		assert_almost_eq(point.y, asked.y, OFF_GROUND, "on the ground at %s" % offset)


func test_every_corner_lies_on_the_ground() -> void:
	var land: TerrainGenerator = GroundFixtures.ground(TestFarm.SEED)
	var worst: float = 0.0
	for corner: Vector3 in MAP.mesh.get_vertices():
		var at: Vector3 = MAP.origin + corner
		worst = maxf(worst, absf(at.y - land.ground_height(at.x, at.z)))
	gut.p("The farm's map is %.2f m off the ground at worst" % worst)
	assert_lt(worst, OFF_GROUND)


func test_the_way_goes_round_the_barn_and_through_the_gate() -> void:
	await _take(_baker)
	var barn: Vector2 = TestFarm.BARN
	var way: PackedVector3Array = _baker.find_path(
		TestFarm.ground_at(barn + Vector2(0, 9)), TestFarm.ground_at(barn + Vector2(0, -9))
	)
	assert_gt(_length(way), 24.0, "round it, not through it")
	assert_lt(way[-1].distance_to(TestFarm.ground_at(barn + Vector2(0, -9))), 0.6, "and all the way")
	for corner: Vector3 in way:
		var off: Vector2 = Vector2(corner.x, corner.z) - TestFarm.AT - barn
		assert_true(absf(off.x) > 7.4 or absf(off.y) > 4.9, "clear of its walls at %s" % off)
	var in_yard: PackedVector3Array = _baker.find_path(
		TestFarm.ground_at(Vector2(-4, 12)), TestFarm.ground_at(TestFarm.YARD)
	)
	assert_lt(in_yard[-1].distance_to(TestFarm.ground_at(TestFarm.YARD)), 0.6)
	assert_lt(_length(in_yard), 21.0, "in by the gate")


func test_a_noise_on_a_roof_is_looked_for_on_the_ground() -> void:
	await _take(_baker)
	var roof: Vector3 = TestFarm.ground_at(TestFarm.BARN + Vector2(5, -3)) + Vector3.UP * 4.2
	var point: Vector3 = _baker.closest_point(roof)
	assert_almost_eq(point.y, GroundFixtures.ground(77).ground_height(point.x, point.z), OFF_GROUND)


func test_two_maps_side_by_side_keep_apart_and_the_origin_moves_neither() -> void:
	var yard: CSGBox3D = CSGBox3D.new()
	yard.size = Vector3(40.0, 1.0, 40.0)
	yard.position = Vector3(0.0, -0.5, 0.0)
	yard.use_collision = true
	yard.collision_layer = PhysicsLayers.WORLD
	add_child_autofree(yard)
	var arena: NavBaker = NavBaker.new()
	add_child_autofree(arena)
	arena.start(yard, AABB(Vector3(-30, -2, -30), Vector3(60, 10, 60)))
	await _take(_baker)
	for frame: int in 600:
		if arena.is_ready():
			break
		await get_tree().physics_frame
	assert_true(arena.is_ready())
	var here: Vector3 = Vector3(5.0, 0.0, -7.0)
	var there: Vector3 = TestFarm.ground_at(Vector2(30, 40))
	var in_arena: Vector3 = arena.closest_point(here)
	var in_farm: Vector3 = _baker.closest_point(there)
	assert_lt(in_arena.distance_to(here), 0.4)
	assert_lt(in_farm.distance_to(there), 0.5)
	assert_gt(_baker.closest_point(here).distance_to(here), 600.0, "the farm has none of the arena")
	assert_gt(arena.closest_point(there).distance_to(there), 600.0, "nor the arena of the farm")
	WorldOrigin.update_origin(TestFarm.middle())
	await wait_physics_frames(2)
	assert_eq(arena.closest_point(here), in_arena)
	assert_eq(_baker.closest_point(there), in_farm)


func test_loading_it_holds_no_frame_up() -> void:
	var path: String = MAP.resource_path
	var started: int = Time.get_ticks_usec()
	var fresh: SiteNav = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var loading: float = (Time.get_ticks_usec() - started) / 1000.0
	started = Time.get_ticks_usec()
	_baker.start_prepared(fresh)
	NavigationServer3D.map_force_update(_baker._map)
	var syncing: float = (Time.get_ticks_usec() - started) / 1000.0
	gut.p("The farm's map: %.2f ms to load, %.2f ms to put on its map" % [loading, syncing])
	assert_lt(loading, HITCH_LIMIT)
	assert_lt(syncing, HITCH_LIMIT)


## The story's farm stands on ground levelled for it.
func test_a_map_is_of_the_ground_with_its_levelled_places() -> void:
	var stamp: SiteStamp = SiteStamp.new()
	stamp.centre = TestFarm.AT
	stamp.level = 30.0
	stamp.inner_radius = 20.0
	stamp.blend = 40.0
	var layout: SiteLayout = SiteLayout.new()
	layout.world_seed = TestFarm.SEED
	layout.stamps = [stamp]
	var land: TerrainGenerator = TerrainGenerator.new(
		GroundFixtures.SETTINGS, TestFarm.SEED, layout
	)
	var map: SiteNav = SiteNavBaking.bake(land, TestFarm.middle(), 12, null, SETTINGS)
	for corner: Vector3 in map.mesh.get_vertices():
		assert_almost_eq(map.origin.y + corner.y, 30.0, OFF_GROUND)
	assert_true(map.is_of(land))
	assert_false(map.is_of(GroundFixtures.ground(TestFarm.SEED)), "nor of the hills without them")
	var moved: SiteLayout = layout.duplicate(true)
	moved.stamps[0].level = 29.0
	assert_false(map.is_of(
		TerrainGenerator.new(GroundFixtures.SETTINGS, TestFarm.SEED, moved)
	), "nor once one is moved")


func test_an_empty_map_says_so() -> void:
	_baker.start_prepared(SiteNav.new())
	await wait_physics_frames(3)
	assert_false(_baker.is_ready())


## Gives `baker` the farm's map; returns after how many physics frames it was
## ready.
func _take(baker: NavBaker) -> int:
	baker.start_prepared(MAP)
	for frame: int in 60:
		if baker.is_ready():
			return frame
		await get_tree().physics_frame
	return 60


static func _length(way: PackedVector3Array) -> float:
	var length: float = 0.0
	for index: int in range(1, way.size()):
		length += way[index].distance_to(way[index - 1])
	return length
