extends GutTest
## The ground's height function: the same on every peer, level where the
## arena stands, and with the relief the game is tuned for.

const SETTINGS: TerrainSettings = preload("res://src/world/default_terrain.tres")
const SEEDS: Array[int] = [1, 77, 4242, 9, 31337, 5, 123456789, GameState.MAX_WORLD_SEED]
## Steepest ground a player can stand on, degrees (default_movement_settings).
const WALKABLE_DEGREES: float = 42.0
## Side of the blocks of heights the pinned digests cover, samples.
const SIDE: int = 33


func _ground(ground_seed: int = 77) -> TerrainGenerator:
	return TerrainGenerator.new(SETTINGS, ground_seed)


func _block(ground: TerrainGenerator, origin: Vector2, spacing: float) -> PackedFloat32Array:
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(SIDE * SIDE)
	return ground.fill_rows(heights, SIDE, 0, SIDE, origin, spacing)


## Slope of the ground at (x, z), degrees.
func _slope(ground: TerrainGenerator, x: float, z: float) -> float:
	return rad_to_deg(ground.ground_normal(x, z).angle_to(Vector3.UP))


func test_the_ground_is_the_same_to_the_last_bit_on_every_build() -> void:
	# Two peers with different ground stand at different heights. When this
	# fails on one platform only, height_at uses something that platform
	# works out differently; when it fails everywhere, the shape of the world
	# was changed, and peers of different versions no longer share it.
	var digest: HashingContext = HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for ground_seed: int in [1, 77, GameState.MAX_WORLD_SEED]:
		var ground: TerrainGenerator = _ground(ground_seed)
		for block: Array in [
			[Vector2(128.0, -32.0), 1.0], [Vector2(640.0, -960.0), 1.0],
			[Vector2(-4096.0, 2048.0), 32.0], [Vector2(7500.0, 0.0), 32.0],
			[Vector2(-5800.0, 5600.0), 8.0],
		]:
			digest.update(_block(ground, block[0], block[1]).to_byte_array())
	assert_eq(
		digest.finish().hex_encode(),
		"1f90ea66c61a49558625d5516c49985ca98296d97b5c3c64d06ed15aa56c6f1e"
	)


func test_the_same_seed_gives_the_same_ground_and_another_gives_another() -> void:
	var at: Vector2 = Vector2(900.0, 400.0)
	assert_eq(_block(_ground(5), at, 1.0), _block(_ground(5), at, 1.0))
	assert_ne(_block(_ground(5), at, 1.0), _block(_ground(6), at, 1.0))


## Whether nothing 40 or 70 m from (x, z) is as high.
func _is_summit(ground: TerrainGenerator, at: Vector2) -> bool:
	var height: float = ground.height_at(at.x, at.y)
	for bearing: int in 12:
		var way: Vector2 = Vector2.from_angle(TAU * bearing / 12.0)
		for out: float in [40.0, 70.0]:
			if ground.height_at(at.x + way.x * out, at.y + way.y * out) >= height:
				return false
	return true


func test_no_place_is_a_summit_in_every_world() -> void:
	var left: PackedVector2Array = []
	for x: int in range(-900, 901, 20):
		for z: int in range(-900, 901, 20):
			if not SETTINGS.pad.has_point(Vector2(x, z)):
				left.append(Vector2(x, z))
	for ground_seed: int in SEEDS:
		var ground: TerrainGenerator = _ground(ground_seed)
		var still: PackedVector2Array = []
		for at: Vector2 in left:
			if _is_summit(ground, at):
				still.append(at)
		left = still
	assert_eq(left.size(), 0, "summits whatever the seed: %s" % left)


## The points at which a noise is always 0, and so a crest, form a regular
## grid. Most of them are nothing more than a place on a crest.
func test_summits_do_not_stand_in_rows() -> void:
	var points: int = 0
	var summits: int = 0
	for ground_seed: int in SEEDS:
		var ground: TerrainGenerator = _ground(ground_seed)
		var moved: Vector2 = Vector2(ground._ridges.offset.x, ground._ridges.offset.y)
		for row: int in range(-9, 26):
			for column: int in range(-9, 26):
				var skew: float = (row + column) * (3.0 - sqrt(3.0)) / 6.0
				var at: Vector2 = Vector2(row - skew, column - skew) * SETTINGS.ridge_wavelength - moved
				if at.length() < 700.0 or at.length() > 6000.0:
					continue
				points += 1
				summits += 1 if _is_summit(ground, at) else 0
	assert_gt(points, 1000)
	assert_lt(float(summits) / points, 0.35, "share of them that are summits")


func test_the_pad_is_exactly_level_whatever_the_seed() -> void:
	var pad: Rect2 = SETTINGS.pad
	for ground_seed: int in SEEDS:
		var ground: TerrainGenerator = _ground(ground_seed)
		var uneven: int = 0
		for x: int in range(int(pad.position.x), int(pad.end.x) + 1, 8):
			for z: int in range(int(pad.position.y), int(pad.end.y) + 1, 8):
				if ground.height_at(x, z) != 0.0 or ground.ground_height(x, z) != 0.0:
					uneven += 1
		assert_eq(uneven, 0, "seed %d" % ground_seed)


func test_the_pad_covers_whole_chunks() -> void:
	for edge: float in [
		SETTINGS.pad.position.x, SETTINGS.pad.position.y, SETTINGS.pad.end.x, SETTINGS.pad.end.y
	]:
		assert_eq(fposmod(edge, TerrainSettings.CHUNK_SIZE), 0.0, "%.0f" % edge)


func test_a_chunk_is_pad_or_it_is_not() -> void:
	assert_eq(TerrainSettings.chunk_at(0.0, 0.0), Vector2i.ZERO)
	assert_eq(TerrainSettings.chunk_at(-0.5, 64.0), Vector2i(-1, 1))
	for coord: Vector2i in [Vector2i(-2, -3), Vector2i(1, -3), Vector2i(-2, 1), Vector2i(1, 1)]:
		assert_true(SETTINGS.is_pad(coord), "corner chunk %s" % coord)
	for coord: Vector2i in [Vector2i(-3, 0), Vector2i(2, 0), Vector2i(0, -4), Vector2i(0, 2)]:
		assert_false(SETTINGS.is_pad(coord), "past the edge, %s" % coord)


func test_the_ground_leaves_the_pad_without_a_step() -> void:
	var pad: Rect2 = SETTINGS.pad
	for ground_seed: int in SEEDS:
		var ground: TerrainGenerator = _ground(ground_seed)
		var highest_lip: float = 0.0
		var steepest: float = 0.0
		for along: int in range(0, 256, 4):
			for off: float in [0.5, 1.5, 4.5, 9.5]:
				for at: Vector2 in [
					Vector2(pad.end.x + off, pad.position.y + along),
					Vector2(pad.position.x - off, pad.position.y + along),
					Vector2(pad.position.x + along, pad.end.y + off),
					Vector2(pad.position.x + along, pad.position.y - off),
				]:
					if off < 1.0:
						highest_lip = maxf(highest_lip, absf(ground.ground_height(at.x, at.y)))
					steepest = maxf(steepest, _slope(ground, at.x, at.y))
		assert_lt(highest_lip, 0.005, "height just past the edge, seed %d" % ground_seed)
		assert_lt(steepest, 1.0, "slope within 10 m of the edge, seed %d" % ground_seed)


func test_little_of_the_ground_is_too_steep_and_none_steeper_than_rays_allow_for() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4
	var steepest: float = 0.0
	for ground_seed: int in SEEDS:
		var ground: TerrainGenerator = _ground(ground_seed)
		var steep: int = 0
		var samples: int = 4000
		for sample: int in samples:
			var slope: float = _slope(
				ground, rng.randf_range(-6000.0, 6000.0), rng.randf_range(-6000.0, 6000.0)
			)
			steep += 1 if slope > 40.0 else 0
			steepest = maxf(steepest, slope)
		assert_lt(float(steep) / samples, 0.03, "share over 40 degrees, seed %d" % ground_seed)
		for sample: int in 1000:
			var bearing: float = rng.randf() * TAU
			var out: float = rng.randf_range(SETTINGS.rim_start, SETTINGS.rim_end)
			steepest = maxf(steepest, _slope(ground, cos(bearing) * out, sin(bearing) * out))
	assert_lt(
		tan(deg_to_rad(steepest)), SETTINGS.steepest_rise * 0.9,
		"steepest_rise is above anything found, with room for what was not"
	)


func test_the_low_sun_reaches_the_pad_over_every_skyline() -> void:
	# The sun stands 11.5 degrees up. Hills within the distance that is drawn
	# stay well below it, seen from eye height anywhere on the pad.
	for ground_seed: int in SEEDS:
		var ground: TerrainGenerator = _ground(ground_seed)
		var highest: float = 0.0
		for from: Vector2 in [Vector2.ZERO, Vector2(120, 120), Vector2(-120, -180)]:
			for bearing: int in range(0, 360, 5):
				var way: Vector2 = Vector2.from_angle(deg_to_rad(bearing))
				for out: int in range(100, 4100, 40):
					var at: Vector2 = from + way * out
					var up: float = ground.height_at(at.x, at.y) - 1.7
					highest = maxf(highest, rad_to_deg(atan2(up, out)))
		assert_lt(highest, 8.0, "skyline, seed %d" % ground_seed)


func test_the_rim_cannot_be_climbed_anywhere_round_the_world() -> void:
	# Somewhere up the wall there is a belt too steep to stand on, unbroken
	# all the way round: over it, every metre is too steep on every bearing.
	for ground_seed: int in [1, 77, GameState.MAX_WORLD_SEED]:
		var ground: TerrainGenerator = _ground(ground_seed)
		var gentlest: float = INF
		for bearing: int in 1440:
			var way: Vector2 = Vector2.from_angle(TAU * bearing / 1440.0)
			for out: int in range(8000, 8080, 5):
				gentlest = minf(gentlest, _slope(ground, way.x * out, way.y * out))
		assert_gt(gentlest, WALKABLE_DEGREES + 8.0, "seed %d" % ground_seed)


func test_the_ground_underfoot_is_flat_between_whole_metres() -> void:
	var ground: TerrainGenerator = _ground()
	var a: float = ground.height_at(700.0, 300.0)
	var b: float = ground.height_at(701.0, 300.0)
	var c: float = ground.height_at(700.0, 301.0)
	var d: float = ground.height_at(701.0, 301.0)
	assert_almost_eq(ground.ground_height(700.0, 300.0), a, 0.0001)
	assert_almost_eq(ground.ground_height(700.5, 300.5), (b + c) * 0.5, 0.0001, "on the diagonal")
	assert_almost_eq(ground.ground_height(700.25, 300.25), (a * 2.0 + b + c) * 0.25, 0.0001)
	assert_almost_eq(ground.ground_height(700.75, 300.75), (d * 2.0 + b + c) * 0.25, 0.0001)


func test_the_normal_is_square_to_the_ground_underfoot() -> void:
	var ground: TerrainGenerator = _ground()
	for at: Vector2 in [Vector2(700.2, 300.3), Vector2(700.8, 300.7), Vector2(-900.6, 411.1)]:
		var normal: Vector3 = ground.ground_normal(at.x, at.y)
		var here: float = ground.ground_height(at.x, at.y)
		var east: float = ground.ground_height(at.x + 0.05, at.y) - here
		var south: float = ground.ground_height(at.x, at.y + 0.05) - here
		assert_almost_eq(normal.length(), 1.0, 0.0001)
		assert_gt(normal.y, 0.0)
		assert_almost_eq(normal.dot(Vector3(0.05, east, 0.0)), 0.0, 0.0001)
		assert_almost_eq(normal.dot(Vector3(0.0, south, 0.05)), 0.0, 0.0001)


func test_a_grid_filled_a_few_rows_at_a_time_is_the_same_grid() -> void:
	var ground: TerrainGenerator = _ground()
	var at: Vector2 = Vector2(512.0, 1024.0)
	var whole: PackedFloat32Array = _block(ground, at, 2.0)
	var parts: PackedFloat32Array = PackedFloat32Array()
	parts.resize(SIDE * SIDE)
	for row: int in range(0, SIDE, 4):
		parts = ground.fill_rows(parts, SIDE, row, mini(row + 4, SIDE), at, 2.0)
	assert_eq(parts, whole)
	assert_almost_eq(whole[3 * SIDE + 7], ground.height_at(512.0 + 14.0, 1024.0 + 6.0), 0.0001)


func test_steep_ground_is_rock_and_gentle_ground_is_soil() -> void:
	var ground: TerrainGenerator = _ground()
	var facing: Callable = func(degrees: float) -> Vector3:
		return Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(degrees))
	assert_eq(ground.surface_for(Vector3.UP), SETTINGS.soil)
	assert_eq(ground.surface_for(facing.call(SETTINGS.rock_slope_start)), SETTINGS.soil)
	assert_eq(ground.surface_for(facing.call(SETTINGS.rock_slope_full)), SETTINGS.rock)
	assert_almost_eq(ground.rock_share(facing.call(SETTINGS.rock_slope_start)), 0.0, 0.0001)
	assert_almost_eq(ground.rock_share(facing.call(SETTINGS.rock_slope_full)), 1.0, 0.0001)
	assert_eq(SETTINGS.soil.id, &"dirt")
	assert_eq(SETTINGS.rock.id, &"stone")
