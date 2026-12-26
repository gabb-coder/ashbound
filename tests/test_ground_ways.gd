extends GutTest
## The worn ways: what the ground's shader is told of them, on the level's own
## ground and on the tiles beside it.

const STREAMING: GroundStreaming = preload("res://src/world/default_ground_streaming.tres")
const STORY_SITES: SiteLayout = preload("res://src/world/sites/story_sites.tres")
const TERRAIN: TerrainSettings = preload("res://src/world/default_terrain.tres")
const SEEDS: Array[int] = [1, 77, 4242, 4871]
## The strip, its ragged edge and a hand's breadth, m: so far from the middle
## of a way a glowing patch has to end.
const STRIP: float = 2.6
## No cart gets up more than this, m per m, over the length of one.
const STEEPEST: float = 0.36
const CART: float = 4.0
## Where the yard's four ways part, x and z.
const MEETING: Vector2 = Vector2(-4, 8)
## Canonical x and z, and both noises there: reckoned by hand from the shader.
const PINNED_NOISE: Array[Vector4] = [
	Vector4(0, 0, 0.9823264, 0.3928343),
	Vector4(100.5, -73.25, 0.3436462, 0.3452023),
	Vector4(-620, -600, 0.8872446, 0.4056814),
	Vector4(4000.75, 3999.5, 0.6588797, 0.3759626),
]

var free_ways: GroundWays = preload("res://src/world/ground/free_ways.tres")
var story_ways: GroundWays = preload("res://src/world/ground/story_ways.tres")


func test_the_yards_ways_are_the_same_in_both_worlds() -> void:
	assert_same(free_ways.also, story_ways.also)
	var yard: WornGround = _free(1).touching(TERRAIN.pad.grow(-2.0 * WornGround.REACH))
	assert_gt(yard.pieces.size(), 10)
	assert_eq(_story().touching(TERRAIN.pad.grow(-2.0 * WornGround.REACH)).pieces, yard.pieces)


func test_there_is_room_for_the_ways_of_every_tile_and_of_the_pad() -> void:
	for worn: WornGround in _all_worlds():
		assert_lt(worn.touching(TERRAIN.pad).pieces.size(), 40, "every pixel of the pad pays for each")
		for size: int in STREAMING.tile_sizes:
			var side: float = STREAMING.smallest_tile * pow(2.0, size)
			for column: int in range(-2, 2):
				for row: int in range(-2, 2):
					var area: Rect2 = Rect2(Vector2(column, row) * side, Vector2.ONE * side)
					if worn.touching(area).pieces.size() > WornGround.MOST:
						fail_test("%s: %d" % [area, worn.touching(area).pieces.size()])
	pass_test("room for all")


func test_no_way_runs_through_a_vent() -> void:
	var sandbox: Node = load("res://src/world/sandbox.tscn").instantiate()
	var level: ShaderMaterial = sandbox.get_node("Ground").material
	var spots: PackedVector4Array = level.get_shader_parameter(&"hot_spots")
	var worn: WornGround = _story()
	for index: int in level.get_shader_parameter(&"hot_spot_count"):
		var spot: Vector4 = spots[index]
		assert_gt(worn.distance_to(spot.x, spot.y), spot.z + STRIP, "vent %d" % index)
	sandbox.free()


## A pixel on either side of the level's edge is drawn with another list of
## pieces, and must find the same way in it.
func test_the_level_and_the_tiles_beside_it_draw_the_same_ways() -> void:
	var pad: Rect2 = TERRAIN.pad
	for worn: WornGround in _all_worlds():
		var level: WornGround = worn.touching(pad)
		var crossings: int = 0
		for corner: Array in [
			[pad.position, Vector2(pad.end.x, pad.position.y), Vector2(0, -1)],
			[pad.end, Vector2(pad.position.x, pad.end.y), Vector2(0, 1)],
			[pad.position, Vector2(pad.position.x, pad.end.y), Vector2(-1, 0)],
			[pad.end, Vector2(pad.end.x, pad.position.y), Vector2(1, 0)],
		]:
			var nearest: float = INF
			for step: int in 321:
				var at: Vector2 = (corner[0] as Vector2).lerp(corner[1], step / 320.0)
				var outside: Vector2 = at + corner[2] * STREAMING.smallest_tile * 0.5
				var tile: Rect2 = Rect2(
					(outside / STREAMING.smallest_tile).floor() * STREAMING.smallest_tile,
					Vector2.ONE * STREAMING.smallest_tile
				)
				var off: float = _shown(level, at)
				nearest = minf(nearest, off)
				if not is_equal_approx(_shown(worn.touching(tile), at), off):
					fail_test("%s: %f on the pad" % [at, off])
			if nearest < 1.0:
				crossings += 1
		assert_eq(crossings, 4, "a road out on every side")


## Where one line goes on from another, neither a gap nor a step in the wear;
## and at the farm no way ends or begins at a stroke.
func test_the_roads_out_go_on_from_the_yards() -> void:
	var ends: Dictionary[Vector2, float] = {}
	for way: GroundWay in free_ways.also.ways:
		assert_lt(way.points[0].distance_to(MEETING), 12.5, "all meet by the spawn")
		ends[way.points[-1]] = way.wear_end
	for ways: GroundWays in [free_ways, story_ways]:
		var known: Dictionary[Vector2, float] = ends.duplicate()
		for way: GroundWay in ways.ways:
			# One that nobody can see the beginning of may begin anywhere.
			if way.wear_start > 0.0:
				assert_true(known.has(way.points[0]), str(way.points[0]))
				assert_eq(known.get(way.points[0]), way.wear_start)
			known[way.points[-1]] = way.wear_end


func test_the_farms_ways_wear_off_before_its_doors() -> void:
	for way: GroundWay in story_ways.ways:
		var goes_on: bool = false
		for other: GroundWay in story_ways.ways:
			goes_on = goes_on or other.points[0] == way.points[-1]
		assert_true(goes_on or way.wear_end <= 0.1, "it ends at %s" % way.points[-1])


func test_a_road_finds_an_easier_way_than_straight_on() -> void:
	for ground_seed: int in SEEDS:
		var ground: TerrainGenerator = TerrainGenerator.new(TERRAIN, ground_seed)
		var climbed: float = 0.0
		var straight: float = 0.0
		for way: GroundWay in free_ways.also.ways + free_ways.ways:
			if way.wanders_on == 0.0:
				continue
			var line: PackedVector2Array = free_ways._wander(way, ground)
			var first: Vector2 = (way.points[-1] - way.points[-2]).normalized()
			var end: Vector2 = line[-1]
			var what: String = "seed %d, from %s" % [ground_seed, line[0]]
			assert_eq(line[0], way.points[-1])
			assert_gt((end - line[0]).dot(first), way.wanders_on * 0.5, what + ": it goes somewhere")
			for at: Vector2 in line:
				if TERRAIN.pad.grow(40.0).has_point(at):
					fail_test(what + ": back in the yard")
			climbed += _climb(line, ground)
			straight += _climb([line[0], line[0] + first * way.wanders_on], ground)
		assert_lt(climbed, straight * 0.8, "seed %d" % ground_seed)


func test_the_same_seed_has_the_same_ways() -> void:
	assert_eq(_free(77).pieces, _free(77).pieces)
	assert_ne(_free(77).pieces, _free(78).pieces)


func test_a_wandering_road_wears_off_to_nothing() -> void:
	var worn: WornGround = _free(77)
	var ends: int = 0
	for share: Vector2 in worn.wear:
		assert_between(share.x, 0.0, 1.0)
		if share.y < 0.0001:
			ends += 1
	assert_eq(ends, 4)


## The old cart track is what leads from one Standing Man to the next: it goes
## close by each, and never under his feet.
func test_the_valley_track_leads_past_every_man_and_a_cart_can_take_it() -> void:
	var worn: WornGround = _story()
	for man: Vector2 in [
		Vector2(-222, -365), Vector2(-286, -424), Vector2(-335, -430), Vector2(-413, -457),
		Vector2(-489, -504), Vector2(-545, -605),
	]:
		assert_between(worn.distance_to(man.x, man.y), 1.5, 12.0, str(man))
	var ground: TerrainGenerator = TerrainGenerator.new(TERRAIN, STORY_SITES.world_seed, STORY_SITES)
	var track: PackedVector2Array = story_ways.ways[0].points
	for index: int in range(1, track.size()):
		var run: Vector2 = track[index] - track[index - 1]
		for step: int in floori(run.length() / CART):
			var from: Vector2 = track[index - 1] + run.normalized() * step * CART
			var to: Vector2 = from + run.normalized() * CART
			var rise: float = ground.height_at(to.x, to.y) - ground.height_at(from.x, from.y)
			assert_lt(absf(rise) / CART, STEEPEST, str(from))


func test_a_material_is_told_of_the_ways_in_its_area_and_of_no_others() -> void:
	var look: ShaderMaterial = load("res://src/world/terrain_ground.tres").duplicate()
	var worn: WornGround = _free(1)
	worn.show_on(look, Rect2(2000, 2000, 32, 32))
	assert_null(look.get_shader_parameter(WornGround.COUNT), "never touched")
	worn.show_on(look, Rect2(-16, 80, 32, 32))
	assert_eq(look.get_shader_parameter(WornGround.COUNT), 1)
	assert_eq((look.get_shader_parameter(WornGround.PIECES) as PackedVector4Array).size(), WornGround.MOST)
	worn.show_on(look, Rect2(2000, 2000, 32, 32))
	assert_eq(look.get_shader_parameter(WornGround.COUNT), 0, "a tile that was given other ground")


## What the shader has of its own is the same as what scripts reckon with.
func test_scripts_and_shader_reckon_with_the_same_numbers() -> void:
	var source: String = FileAccess.get_file_as_string("res://src/world/shaders/ash_surface.gdshaderinc")
	assert_string_contains(source, "uniform vec4 ways[%d];" % WornGround.MOST)
	assert_string_contains(source, "uniform vec2 way_wear[%d];" % WornGround.MOST)
	assert_string_contains(source, "const float WAY_REACH = %.1f;" % WornGround.REACH)
	var stony: Vector2 = GroundPatches.STONY
	assert_string_contains(source, "uniform vec2 stony_range = vec2(%.2f, %.2f);" % [stony.x, stony.y])
	assert_string_contains(source, "uniform vec3 macro_cells_m = vec3(%.1f," % GroundPatches.CELL)


func test_stony_patches_are_where_they_always_were() -> void:
	var stony: float = 0.0
	for column: int in 100:
		for row: int in 100:
			stony += GroundPatches.stony(column * 11.0 - 550.0, row * 11.0 - 550.0) / 10000.0
	assert_between(stony, 0.35, 0.5, "share of the ground")
	for point: Vector4 in PINNED_NOISE:
		var noise: Vector2 = GroundPatches.noise(point.x, point.y, GroundPatches.CELL, GroundPatches.NOISE)
		assert_almost_eq(noise, Vector2(point.z, point.w), Vector2.ONE * 0.00001)


func _free(ground_seed: int) -> WornGround:
	return free_ways.worn_on(TerrainGenerator.new(TERRAIN, ground_seed))


func _story() -> WornGround:
	return story_ways.worn_on(TerrainGenerator.new(TERRAIN, STORY_SITES.world_seed, STORY_SITES))


func _all_worlds() -> Array[WornGround]:
	var worlds: Array[WornGround] = [_story()]
	for ground_seed: int in SEEDS:
		worlds.append(_free(ground_seed))
	return worlds


## How far the nearest way is, as far as it matters.
func _shown(worn: WornGround, at: Vector2) -> float:
	return minf(worn.distance_to(at.x, at.y), WornGround.REACH)


## Height climbed and lost along `line`, m.
func _climb(line: PackedVector2Array, ground: TerrainGenerator) -> float:
	var sum: float = 0.0
	for index: int in range(1, line.size()):
		var before: float = ground.height_at(line[index - 1].x, line[index - 1].y)
		var steps: int = ceili(line[index - 1].distance_to(line[index]) / CART)
		for step: int in steps:
			var at: Vector2 = line[index - 1].lerp(line[index], (step + 1.0) / steps)
			var height: float = ground.height_at(at.x, at.y)
			sum += absf(height - before)
			before = height
	return sum
