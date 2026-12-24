extends GutTest
## Levelled places in the ordinary land (SiteStamp, SiteLayout): the ground
## has them wherever it is asked about, and is the old ground to the last bit
## everywhere else.

const SEED: int = 77
const SIDE: int = 65
const SHELF_AT: Vector2 = Vector2(700.0, 300.0)

var _natural: TerrainGenerator = GroundFixtures.ground(SEED)


func _shelf() -> SiteStamp:
	var stamp: SiteStamp = SiteStamp.new()
	stamp.id = &"shelf"
	stamp.centre = SHELF_AT
	stamp.level = 12.5
	stamp.inner_radius = 30.0
	stamp.blend = 60.0
	return stamp


func _cutting() -> SiteStamp:
	var stamp: SiteStamp = SiteStamp.new()
	stamp.id = &"cutting"
	stamp.centre = Vector2(-700.0, -500.0)
	stamp.run = Vector2(60.0, 80.0)
	stamp.level = 4.0
	stamp.rise = 5.0
	stamp.inner_radius = 8.0
	stamp.blend = 40.0
	return stamp


func _world(stamps: Array[SiteStamp]) -> TerrainGenerator:
	var layout: SiteLayout = SiteLayout.new()
	layout.world_seed = SEED
	layout.stamps = stamps
	return TerrainGenerator.new(GroundFixtures.SETTINGS, SEED, layout)


func _block(of: TerrainGenerator, corner: Vector2, spacing: float) -> PackedFloat32Array:
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(SIDE * SIDE)
	return of.fill_rows(heights, SIDE, 0, SIDE, corner, spacing)


func test_a_world_without_a_layout_is_the_old_one() -> void:
	assert_null(_natural.layout)
	assert_null(_natural.natural)


func test_the_floor_is_level_and_the_ground_beyond_untouched() -> void:
	var stamp: SiteStamp = _shelf()
	var ground: TerrainGenerator = _world([stamp])
	for off: Vector2 in [Vector2.ZERO, Vector2(30, 0), Vector2(-20, 21), Vector2(0, -30)]:
		assert_eq(ground.height_at(SHELF_AT.x + off.x, SHELF_AT.y + off.y), 12.5, "%s" % off)
	var differ: int = 0
	for bearing: int in 360:
		for out: float in [90.0, 90.001, 95.0, 300.0]:
			var at: Vector2 = SHELF_AT + Vector2.from_angle(deg_to_rad(bearing)) * out
			if stamp.distance_to(at.x, at.y) >= stamp.outer_radius():
				differ += 1 if ground.height_at(at.x, at.y) != _natural.height_at(at.x, at.y) else 0
	assert_eq(differ, 0)


func test_the_edge_goes_over_into_the_land_without_a_step() -> void:
	var ground: TerrainGenerator = _world([_shelf(), _cutting()])
	for way: Vector2 in [Vector2.RIGHT, Vector2.UP, Vector2(0.6, 0.8)]:
		var steepest: float = 0.0
		var before: float = ground.height_at(SHELF_AT.x, SHELF_AT.y)
		for step: int in range(1, 1000):
			var at: Vector2 = SHELF_AT + way * step * 0.1
			var here: float = ground.height_at(at.x, at.y)
			steepest = maxf(steepest, absf(here - before) / 0.1)
			before = here
		assert_lt(steepest, 1.0, "nowhere a step, %s" % way)


## Every height of a block that has a place in it, and every single point of
## it, in all the ways the ground is asked about.
func test_blocks_and_single_points_agree_to_the_last_bit() -> void:
	var ground: TerrainGenerator = _world([_shelf(), _cutting()])
	for corner: Vector2 in [Vector2(640, 256), Vector2(704, 320), Vector2(-704, -512), Vector2(-512, 0)]:
		for spacing: float in [1.0, 4.0]:
			var heights: PackedFloat32Array = _block(ground, corner, spacing)
			var single: PackedFloat32Array = PackedFloat32Array()
			for row: int in SIDE:
				for column: int in SIDE:
					single.append(ground.height_at(corner.x + column * spacing, corner.y + row * spacing))
			assert_eq(heights, single, "%s, every %.0f m" % [corner, spacing])


func test_a_block_filled_a_few_rows_at_a_time_is_the_same_block() -> void:
	var ground: TerrainGenerator = _world([_shelf()])
	var corner: Vector2 = Vector2(640.0, 192.0)
	var parts: PackedFloat32Array = PackedFloat32Array()
	parts.resize(SIDE * SIDE)
	for row: int in range(0, SIDE, 4):
		parts = ground.fill_rows(parts, SIDE, row, mini(row + 4, SIDE), corner, 1.0)
	assert_eq(parts, _block(ground, corner, 1.0))


func test_blocks_no_place_touches_are_the_old_ones() -> void:
	var ground: TerrainGenerator = _world([_shelf(), _cutting()])
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var differ: int = 0
	var looked_at: int = 0
	for block: int in 60:
		var spacing: float = [1.0, 2.0, 16.0][block % 3]
		var corner: Vector2 = Vector2(rng.randi_range(-3000, 3000), rng.randi_range(-3000, 3000))
		var area: Rect2 = Rect2(corner, Vector2.ONE * (SIDE - 1) * spacing)
		if ground.layout.touching(area).is_empty():
			looked_at += 1
			differ += 1 if _block(ground, corner, spacing) != _block(_natural, corner, spacing) else 0
	assert_gt(looked_at, 30)
	assert_eq(differ, 0)


## The part of a block a place does not reach, too.
func test_beside_a_place_the_block_it_is_in_is_the_old_one() -> void:
	var stamp: SiteStamp = _shelf()
	var corner: Vector2 = SHELF_AT + Vector2(20.0, 20.0)
	var with: PackedFloat32Array = _block(_world([stamp]), corner, 2.0)
	var without: PackedFloat32Array = _block(_natural, corner, 2.0)
	var changed: int = 0
	for index: int in with.size():
		var at: Vector2 = corner + Vector2(index % SIDE, index / SIDE) * 2.0
		if stamp.distance_to(at.x, at.y) >= stamp.outer_radius():
			if with[index] != without[index]:
				fail_test("changed at %s" % at)
				return
		else:
			changed += 1 if with[index] != without[index] else 0
	assert_gt(changed, 500)


func test_solid_ground_normals_and_rays_have_the_place_too() -> void:
	var ground: TerrainGenerator = _world([_shelf()])
	assert_almost_eq(ground.ground_height(SHELF_AT.x + 3.3, SHELF_AT.y - 7.6), 12.5, 0.00001)
	assert_eq(ground.ground_normal(SHELF_AT.x + 3.3, SHELF_AT.y - 7.6), Vector3.UP)
	var above: Vector3 = Vector3(SHELF_AT.x + 4.2, 40.0, SHELF_AT.y + 1.1)
	assert_almost_eq(ground.cast(above, above + Vector3.DOWN * 60.0).y, 12.5, 0.0001)
	var along: Vector3 = ground.cast(above, Vector3(SHELF_AT.x - 25.0, 12.0, SHELF_AT.y - 6.0))
	assert_almost_eq(along.y, 12.5, 0.0001)


func test_a_cutting_climbs_from_one_end_to_the_other() -> void:
	var stamp: SiteStamp = _cutting()
	var ground: TerrainGenerator = _world([stamp])
	assert_eq(ground.height_at(-700.0, -500.0), 4.0)
	assert_almost_eq(ground.height_at(-670.0, -460.0), 6.5, 0.0001)
	assert_almost_eq(ground.height_at(-640.0, -420.0), 9.0, 0.0001)
	assert_almost_eq(stamp.distance_to(-670.0 + 8.0, -460.0 - 6.0), 10.0, 0.0001, "beside it")
	assert_almost_eq(stamp.distance_to(-703.0, -504.0), 5.0, 0.0001, "before its first end")


func test_a_bowl_is_lowest_in_the_middle() -> void:
	var stamp: SiteStamp = _shelf()
	stamp.dish = 2.0
	var ground: TerrainGenerator = _world([stamp])
	assert_eq(ground.height_at(SHELF_AT.x, SHELF_AT.y), 12.5)
	assert_almost_eq(ground.height_at(SHELF_AT.x + 15.0, SHELF_AT.y), 13.0, 0.0001)
	assert_almost_eq(ground.height_at(SHELF_AT.x, SHELF_AT.y + 30.0), 14.5, 0.0001)


func test_some_of_the_relief_can_stay() -> void:
	var stamp: SiteStamp = _shelf()
	stamp.evenness = 0.75
	var there: float = _natural.height_at(SHELF_AT.x + 9.0, SHELF_AT.y)
	var here: float = _world([stamp]).height_at(SHELF_AT.x + 9.0, SHELF_AT.y)
	assert_almost_eq(here, lerpf(there, 12.5, 0.75), 0.0001)


func test_where_two_overlap_the_later_one_has_its_way() -> void:
	var later: SiteStamp = _shelf()
	later.centre += Vector2(70.0, 0.0)
	later.level = 9.0
	var ground: TerrainGenerator = _world([_shelf(), later])
	assert_eq(ground.height_at(SHELF_AT.x + 70.0, SHELF_AT.y), 9.0)
	assert_ne(ground.height_at(SHELF_AT.x, SHELF_AT.y), 12.5)
	assert_eq(ground.height_at(SHELF_AT.x - 20.0, SHELF_AT.y), 12.5, "out of the other's reach")


func test_a_place_across_the_middle_of_the_world_is_found_from_every_side() -> void:
	# Coordinates of both signs share the squares places are looked up by.
	var stamp: SiteStamp = _shelf()
	stamp.centre = Vector2(0.0, -600.0)
	stamp.blend = 250.0
	var ground: TerrainGenerator = _world([stamp])
	for x: int in range(-270, 271, 30):
		var height: float = _natural.height_at(x, -600.0)
		assert_eq(ground.height_at(x, -600.0), stamp.shape(x, -600.0, height), "%d" % x)
