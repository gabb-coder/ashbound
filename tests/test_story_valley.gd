extends GutTest
## The valley the story is played in (story_sites.tres), frozen: every peer
## has the same to the last bit, and what tools/story/find_valley.tscn chose
## it for is there. When a place in it is moved on purpose, pin it anew.

var _sites: SiteLayout = preload("res://src/world/sites/story_sites.tres")
const Way: GDScript = preload("res://tests/manual/valley_way.gd")
const PIN: String = "b4e99bc3ce1756a1da266ace518f2cc127bd343b9ebf4b29f019ca0a3776ae95"
const EYES: float = 1.62
const SIDE: int = 65
## Of a man, this much has to show, m from his feet up.
const SHOWS_FROM: float = 0.7
const SEEN_FROM_HIGH_EAR: Array[Vector3] = [
	Vector3(6.5, 0.6, -17.0), Vector3(-7.0, 0.6, -20.0), Vector3(15.0, 0.6, -3.0),
	Vector3(-15.0, 0.6, 3.0), Vector3(1.0, 0.6, 11.0), Vector3(-20.0, 0.6, -38.0),
	Vector3(24.0, 0.6, -44.0), Vector3(0.0, 2.0, -72.0),
]
## Blocks whose natural ground test_terrain_generator.gd pins, x and z, m.
const PINNED: Array[Rect2] = [
	Rect2(128, -32, 32, 32), Rect2(640, -960, 32, 32), Rect2(-4096, 2048, 1024, 1024),
	Rect2(7500, 0, 1024, 1024), Rect2(-5800, 5600, 256, 256),
]

var _ground: TerrainGenerator = TerrainGenerator.new(
	GroundFixtures.SETTINGS, _sites.world_seed, _sites
)


func _above(at: Vector2, height: float) -> Vector3:
	return Vector3(at.x, _ground.ground_height(at.x, at.y) + height, at.y)


func _is_in_sight(from: Vector3, to: Vector3) -> bool:
	return not _ground.cast(from, to).is_finite()


func test_the_valley_is_the_same_to_the_last_bit_on_every_build() -> void:
	var digest: HashingContext = HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for stamp: SiteStamp in _sites.stamps:
		for spacing: float in [1.0, 4.0]:
			var heights: PackedFloat32Array = PackedFloat32Array()
			heights.resize(SIDE * SIDE)
			var corner: Vector2 = stamp.centre - Vector2.ONE * spacing * 32.0
			digest.update(_ground.fill_rows(heights, SIDE, 0, SIDE, corner, spacing).to_byte_array())
	assert_eq(digest.finish().hex_encode(), PIN)


func test_the_places_are_level() -> void:
	for id: StringName in [&"farm", &"kennels", &"high_ear"]:
		var stamp: SiteStamp = _sites.get_stamp(id)
		var uneven: int = 0
		var looked_at: int = 0
		var bounds: Rect2 = stamp.bounds()
		for x: int in range(int(bounds.position.x), int(bounds.end.x)):
			for z: int in range(int(bounds.position.y), int(bounds.end.y)):
				if stamp.distance_to(x, z) <= stamp.inner_radius:
					looked_at += 1
					uneven += 1 if _ground.height_at(x, z) != stamp.level else 0
		assert_gt(looked_at, 300, id)
		assert_eq(uneven, 0, id)


func test_their_edges_are_as_wide_as_they_have_to_be() -> void:
	for stamp: SiteStamp in _sites.stamps:
		var difference: float = 0.0
		var bounds: Rect2 = stamp.bounds()
		for x: int in range(int(bounds.position.x), int(bounds.end.x)):
			for z: int in range(int(bounds.position.y), int(bounds.end.y)):
				if stamp.distance_to(x, z) <= stamp.inner_radius:
					var by_nature: float = _ground.natural.height_at(x, z)
					difference = maxf(difference, absf(by_nature - stamp.level))
		assert_gte(stamp.blend, SiteStamp.BLEND_PER_HEIGHT * difference, stamp.id)


func test_they_are_clear_of_the_yard_and_of_the_ground_free_roam_is_pinned_by() -> void:
	for stamp: SiteStamp in _sites.stamps:
		assert_gt(stamp.distance_to(0.0, 0.0) - stamp.outer_radius(), 450.0, stamp.id)
	for block: Rect2 in PINNED:
		assert_eq(_sites.touching(block).size(), 0, "%s" % block)


func test_the_whole_yard_is_in_sight_from_high_ear() -> void:
	var eyes: Vector3 = _above(Way.HIGH_EAR, EYES)
	for target: Vector3 in SEEN_FROM_HIGH_EAR:
		assert_true(_is_in_sight(eyes, target), "%s" % target)


func test_the_farm_can_be_shot_down_at_from_the_overlook() -> void:
	var farm: SiteStamp = _sites.get_stamp(&"farm")
	assert_between(Way.OVERLOOK.distance_to(Way.BARN), 80.0, 160.0)
	assert_gt(_above(Way.OVERLOOK, 0.0).y, farm.level + 10.0)
	var eyes: Vector3 = _above(Way.OVERLOOK, EYES)
	for x: int in range(-30, 31, 10):
		for z: int in range(-20, 21, 10):
			var to: Vector3 = _above(farm.centre + Vector2(x, z), 1.0)
			assert_true(_is_in_sight(eyes, to), "%s" % to)


## The yard lies at 0 m, and the last 250 m go up again out of a dip.
func test_the_farm_is_come_to_uphill() -> void:
	var out: PackedVector2Array = Way.LINES["out"]
	assert_gt(_above(out[-1], 0.0).y, _above(out[0], 0.0).y + 10.0)
	assert_gt(_above(out[-1], 0.0).y, _above(out[-4], 0.0).y + 3.0)


## From beside each man the next is near, in sight, and gently reached.
func test_one_man_leads_to_the_next_all_the_way_round() -> void:
	for leg: String in Way.LINES:
		if leg == "down":
			# The way up once more; nobody has to be led down it.
			continue
		var line: PackedVector2Array = Way.LINES[leg]
		for index: int in line.size() - 1:
			var from: Vector2 = line[index]
			var to: Vector2 = line[index + 1]
			var name_of: String = "%s, man %d" % [leg, index]
			assert_lt(from.distance_to(to), 110.0, name_of)
			assert_true(_is_in_sight(_above(from, EYES), _above(to, SHOWS_FROM)), name_of)
			var least_up: float = 1.0
			for step: int in 101:
				var at: Vector2 = from.lerp(to, step / 100.0)
				least_up = minf(least_up, _ground.ground_normal(at.x, at.y).y)
			assert_lt(rad_to_deg(acos(least_up)), 30.0, name_of)
