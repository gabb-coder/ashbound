extends GutTest
## TerrainGenerator.cast against the physics engine: rays at the same
## triangles built as a mesh, which the engine tests one by one.

const SETTINGS: TerrainSettings = preload("res://src/world/default_terrain.tres")
## A block of steep ground, m from its corner and its size.
const CORNER: Vector2i = Vector2i(640, 640)
const SIZE: int = 128
## Rays that pass this close to a crest may be judged either way: the engine
## works in 32-bit numbers, m.
const TIE: float = 0.002

var _ground: TerrainGenerator = TerrainGenerator.new(SETTINGS, 77)
var _space: PhysicsDirectSpaceState3D


func before_all() -> void:
	WorldOrigin.reset()


func before_each() -> void:
	_space = get_tree().root.find_world_3d().direct_space_state


func _add_mesh_of_the_ground() -> void:
	var heights: PackedFloat32Array = PackedFloat32Array()
	var side: int = SIZE + 1
	heights.resize(side * side)
	heights = _ground.fill_rows(heights, side, 0, side, Vector2(CORNER), 1.0)
	var corner: Callable = func(x: int, z: int) -> Vector3:
		return Vector3(CORNER.x + x, heights[z * side + x], CORNER.y + z)
	var faces: PackedVector3Array = PackedVector3Array()
	for z: int in SIZE:
		for x: int in SIZE:
			for at: Vector2i in [
				Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1),
				Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1),
			]:
				faces.append(corner.call(x + at.x, z + at.y))
	var mesh: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	mesh.set_faces(faces)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = mesh
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	body.add_child(shape)
	add_child_autofree(body)


func _physics_hit(from: Vector3, to: Vector3) -> Vector3:
	var hit: Dictionary = _space.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, PhysicsLayers.WORLD)
	)
	return hit["position"] if not hit.is_empty() else Vector3.INF


## Whether moving the ray up or down by TIE changes whether it hits.
func _is_a_tie(from: Vector3, to: Vector3) -> bool:
	var up: Vector3 = Vector3.UP * TIE
	var higher: bool = _ground.cast(from + up, to + up).is_finite()
	return higher != _ground.cast(from - up, to - up).is_finite()


func test_it_meets_the_ground_where_the_physics_engine_does() -> void:
	_add_mesh_of_the_ground()
	await wait_physics_frames(2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var hits: int = 0
	var differ: int = 0
	var ties: int = 0
	var worst: float = 0.0
	for ray: int in 6000:
		var length: float = [2.0, 14.7, 40.0, 110.0][ray % 4]
		var from: Vector3 = Vector3(rng.randf(), 0.0, rng.randf()) * (SIZE - 2.0)
		from += Vector3(CORNER.x + 1.0, 0.0, CORNER.y + 1.0)
		var bearing: float = rng.randf() * TAU
		var to: Vector3 = from + Vector3(cos(bearing), 0.0, sin(bearing)) * length
		var inside: Rect2 = Rect2(CORNER, Vector2(SIZE, SIZE)).grow(-1.0)
		if not inside.has_point(Vector2(to.x, to.z)):
			continue
		from.y = _ground.ground_height(from.x, from.z) + rng.randf_range(0.05, 3.0)
		to.y = _ground.ground_height(to.x, to.z) + rng.randf_range(-1.0, 3.0)
		var expected: Vector3 = _physics_hit(from, to)
		var found: Vector3 = _ground.cast(from, to)
		hits += 1 if expected.is_finite() else 0
		if expected.is_finite() != found.is_finite():
			if _is_a_tie(from, to):
				ties += 1
			else:
				differ += 1
		elif expected.is_finite():
			worst = maxf(worst, expected.distance_to(found))
	gut.p("%d hits, %d too close to call, worst %.4f m apart" % [hits, ties, worst])
	assert_gt(hits, 800, "enough of the rays met the ground")
	assert_eq(differ, 0, "rays the engine judges otherwise")
	assert_lt(ties, 5)
	assert_lt(worst, 0.05, "m between where each met it")


func test_a_ray_straight_down_finds_the_ground_underfoot() -> void:
	var at: Vector3 = Vector3(700.3, 100.0, 710.8)
	var height: float = _ground.ground_height(at.x, at.z)
	var found: Vector3 = _ground.cast(at, at + Vector3.DOWN * 200.0)
	assert_almost_eq(found, Vector3(at.x, height, at.z), Vector3.ONE * 0.001)
	assert_false(_ground.cast(at, at + Vector3.DOWN * 20.0).is_finite(), "it ends in the air")
	assert_false(_ground.cast(at, at + Vector3.UP * 200.0).is_finite())


func test_a_ray_along_whole_metres_and_through_corners_is_followed() -> void:
	# Straight along the lines between squares, and across their corners,
	# both ways.
	for way: Vector3 in [
		Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, Vector3(1, 0, 1),
		Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1),
	]:
		var from: Vector3 = Vector3(700.0, 0.0, 700.0)
		from.y = _ground.ground_height(from.x, from.z) + 2.0
		var to: Vector3 = from + way * 40.0
		to.y = _ground.ground_height(to.x, to.z) - 1.0
		var found: Vector3 = _ground.cast(from, to)
		assert_true(found.is_finite(), "towards %s" % way)
		assert_almost_eq(found.y, _ground.ground_height(found.x, found.z), 0.001)


func test_a_ray_from_under_the_ground_comes_out_as_it_does_of_a_chunk() -> void:
	var at: Vector3 = Vector3(700.3, 0.0, 710.8)
	at.y = _ground.ground_height(at.x, at.z) - 1.0
	_add_mesh_of_the_ground()
	await wait_physics_frames(2)
	assert_false(_physics_hit(at, at + Vector3.UP * 5.0).is_finite())
	assert_false(_ground.cast(at, at + Vector3.UP * 5.0).is_finite())


func test_a_high_ray_over_a_long_way_misses_no_hill() -> void:
	# Against the same ray taken in short pieces, which never leave the
	# ground's reach.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2
	var hits: int = 0
	for ray: int in 60:
		var from: Vector3 = Vector3(rng.randf_range(600, 3000), 0.0, rng.randf_range(600, 3000))
		var bearing: float = rng.randf() * TAU
		var to: Vector3 = from + Vector3(cos(bearing), 0.0, sin(bearing)) * 600.0
		from.y = _ground.height_at(from.x, from.z) + 30.0
		to.y = _ground.height_at(to.x, to.z) + 5.0
		var expected: Vector3 = Vector3.INF
		for piece: int in 300:
			expected = _ground.cast(from.lerp(to, piece / 300.0), from.lerp(to, (piece + 1) / 300.0))
			if expected.is_finite():
				break
		var found: Vector3 = _ground.cast(from, to)
		assert_eq(found.is_finite(), expected.is_finite())
		if found.is_finite() and expected.is_finite():
			hits += 1
			assert_almost_eq(found, expected, Vector3.ONE * 0.05)
	assert_between(hits, 5, 55, "some met a hill and some did not")
