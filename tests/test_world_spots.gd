extends GutTest
## The places the open world check (tests/manual/world_smoke.sh) picks are
## there, whatever fills the land: without a hill and a building to shoot at it
## would fail for reasons of its own, or check nothing.

const WorldSmoke: GDScript = preload("res://tests/manual/world_smoke.gd")
const WorldSpots: GDScript = preload("res://tests/manual/world_spots.gd")
const TERRAIN: TerrainSettings = preload("res://src/world/default_terrain.tres")
## world_smoke.sh asks for a hillside further off than this, m.
const FAR: float = 200.0
## The chunks round the runner that it has loaded, on each side of its own.
const LOADED: int = 1


func before_each() -> void:
	WorldOrigin.reset()


func _check_seed(of_seed: int) -> void:
	var spots: WorldSpots = WorldSpots.new(
		of_seed, WorldSmoke.HOST_NEAR, WorldSmoke.LATE_NEAR, WorldSmoke.RUN_NEAR,
		WorldSmoke.RUN_WAY, WorldSmoke.RUN_LENGTH
	)
	var ground: TerrainGenerator = TerrainGenerator.new(TERRAIN, of_seed)
	var end: Vector2 = spots.run_from + WorldSmoke.RUN_WAY * WorldSmoke.RUN_LENGTH
	gut.p("seed %d: run from %v, hill %v, building %v" % [
		of_seed, spots.run_from, spots.hill_at, spots.wall_at,
	])
	assert_true(spots.hill_at.is_finite() and spots.wall_at.is_finite(), "both are found")
	assert_gt(end.distance_to(Vector2(spots.hill_at.x, spots.hill_at.z)), FAR)
	assert_almost_eq(
		spots.hill_at.y, ground.ground_height(spots.hill_at.x, spots.hill_at.z), 0.05,
		"the hill is ground"
	)
	assert_gt(
		spots.wall_at.y, ground.ground_height(spots.wall_at.x, spots.wall_at.z) + 0.05,
		"the building is not"
	)
	var apart: Vector2i = (
		TerrainSettings.chunk_at(end.x, end.y)
		- TerrainSettings.chunk_at(spots.wall_at.x, spots.wall_at.z)
	).abs()
	assert_gt(maxi(apart.x, apart.y), LOADED + 1, "and nobody has loaded it")
	assert_lt(spots.run_from.y, WorldOrigin.shift_threshold, "the run crosses the shift")
	assert_gt(end.y, WorldOrigin.shift_threshold)


func test_the_checks_own_ground_has_everything_it_needs() -> void:
	_check_seed(WorldSmoke.HOST_GROUND_SEED)


func test_so_has_other_ground() -> void:
	for of_seed: int in [1, WorldSmoke.CLIENT_GROUND_SEED]:
		_check_seed(of_seed)


## The sights as they have to be, against the flight the game itself works out.
func test_sights_bring_a_round_onto_its_point() -> void:
	var eye: Vector3 = Vector3(20.0, 5.0, -30.0)
	for point: Vector3 in [Vector3(120.0, 5.0, -30.0), Vector3(-200.0, 30.0, 240.0)]:
		var aim: Vector2 = WorldSpots.sights_on(point, eye)
		var nearest: float = INF
		var before: Vector3 = eye
		for offset: Vector3 in WorldSpots._path(aim):
			nearest = minf(nearest, Geometry3D.get_closest_point_to_segment(
				point, before, eye + offset
			).distance_to(point))
			before = eye + offset
		assert_lt(nearest, 0.05)
