extends GutTest
## Where Chapter 2 happens (content/ch2/places.tres), held to the story's
## valley: every place lies on the ground, the crew wakes on ground it can
## stand on, and one Standing Man leads to the next.

const FURTHEST: float = 120.0
const STEEPEST: float = 20.0
const WAKE_SLOPE: float = 15.0
const APART: float = 1.4
## From a man's middle, m.
const CLEAR_OF_MEN: float = 1.4
## Eight: VitalsRoster looks past as many spots as there are players.
const SPOTS: int = 8
const SUN_WEST_OF_NORTH: float = 39.0
const SUN_HEIGHT: float = 7.0

var _sites: SiteLayout = preload("res://src/world/sites/story_sites.tres")
var _places: ChapterPlaces = load("res://src/story/content/ch2/places.tres")
var _land: TerrainGenerator = TerrainGenerator.new(
	GroundFixtures.SETTINGS, _sites.world_seed, _sites
)


func _flat(id: StringName) -> Vector2:
	return StoryGroundChecks.flat(_places.at[id])


func _all_spots() -> Array[PackedVector3Array]:
	var found: Array[PackedVector3Array] = [_places.start]
	for wake: StoryWakePlace in _places.wakes:
		found.append(wake.spots)
	return found


func test_every_place_lies_on_the_ground() -> void:
	for id: StringName in _places.at:
		var at: Vector3 = _places.at[id]
		assert_almost_eq(at.y, _land.ground_height(at.x, at.z), 0.01, id)
	for spots: PackedVector3Array in _all_spots():
		for spot: Vector3 in spots:
			assert_almost_eq(spot.y, _land.ground_height(spot.x, spot.z), 0.02, "%s" % spot)


func test_there_is_room_to_wake_on_ground_one_can_stand_on() -> void:
	for spots: PackedVector3Array in _all_spots():
		assert_eq(spots.size(), SPOTS)
		for index: int in spots.size():
			var spot: Vector2 = StoryGroundChecks.flat(spots[index])
			assert_lt(StoryGroundChecks.slope(_land, spot), WAKE_SLOPE, "%s" % spot)
			for other: int in index:
				assert_gt(spots[other].distance_to(spots[index]), APART, "%s" % spot)
			for man: StringName in _places.men:
				assert_gt(_flat(man).distance_to(spot), CLEAR_OF_MEN, man)


func test_one_man_leads_to_the_next() -> void:
	var line: Array[Vector2] = [StoryGroundChecks.flat(_places.start[0])]
	for man: StringName in _places.men:
		if man != &"man.tag":
			line.append(_flat(man))
	for index: int in line.size() - 1:
		var why: String = StoryGroundChecks.why_not_led(
			_land, line[index], line[index + 1], FURTHEST, STEEPEST
		)
		assert_eq(why, "", "from %s" % line[index])
	# The way out of the farm is by the ledge again.
	assert_eq(StoryGroundChecks.why_not_led(
		_land, _flat(&"man.tag"), _flat(&"man.ledge"), FURTHEST, STEEPEST), "")


func test_the_farm_is_first_seen_from_beside_the_fallen_man() -> void:
	var roof: Vector3 = _places.at[&"barn"] + Vector3.UP * 4.5
	for man: StringName in [&"man.one", &"man.two"]:
		assert_false(StoryGroundChecks.is_in_sight(
			_land, StoryGroundChecks.above(_land, _flat(man), StoryGroundChecks.EYES), roof), man)
	for man: StringName in [&"man.three", &"man.four", &"man.five", &"man.ledge"]:
		assert_true(StoryGroundChecks.is_in_sight(
			_land, StoryGroundChecks.above(_land, _flat(man), StoryGroundChecks.EYES), roof), man)


func test_the_farm_is_level_and_the_evening_sun_reaches_it() -> void:
	for id: StringName in [&"farm", &"coat", &"yard", &"barn", &"water", &"man.tag"]:
		assert_eq(_places.at[id].y, 14.0, id)
	var azimuth: float = deg_to_rad(SUN_WEST_OF_NORTH)
	var height: float = deg_to_rad(SUN_HEIGHT)
	var sun: Vector3 = Vector3(
		-sin(azimuth) * cos(height), sin(height), -cos(azimuth) * cos(height)
	)
	for id: StringName in [&"farm", &"coat", &"hooks", &"man.tag", &"man.ledge"]:
		var from: Vector3 = _places.at[id] + Vector3.UP
		assert_true(StoryGroundChecks.is_in_sight(_land, from, from + sun * 3000.0), id)
