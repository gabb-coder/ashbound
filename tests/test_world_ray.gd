extends GutTest
## WorldRay: long rays over height maps, and ground that is not loaded.

const CHUNK: int = GroundFixtures.CHUNK
## Steep ground: chunk (10, 10) and the two after it each way.
const FIRST: Vector2i = Vector2i(10, 10)
const CORNER: Vector2i = FIRST * CHUNK
const SIZE: int = CHUNK * 3
## The mesh to judge by stands on a layer of its own.
const REFERENCE: int = PhysicsLayers.INTERACTABLE

var _ground: TerrainGenerator = GroundFixtures.ground()
var _space: PhysicsDirectSpaceState3D
var _loaded: Dictionary[Vector2i, bool] = {}


func before_each() -> void:
	WorldOrigin.reset()
	_loaded.clear()
	_space = get_tree().root.find_world_3d().direct_space_state


func after_each() -> void:
	WorldRay.far_ground = null
	WorldOrigin.reset()


func _load_chunk(coord: Vector2i) -> void:
	var body: StaticBody3D = GroundFixtures.height_map(_ground, coord * CHUNK, CHUNK)
	add_child_autofree(body)
	body.position = WorldOrigin.to_local(body.position)
	_loaded[coord] = true


## Makes the ground that is not loaded count, reported as `reports`.
func _stream(reports: Node = self) -> void:
	WorldRay.far_ground = FarGround.new(
		_ground, reports, func(coord: Vector2i) -> bool: return _loaded.has(coord)
	)


func _add_reference() -> void:
	var mesh: StaticBody3D = GroundFixtures.mesh(_ground, CORNER, SIZE)
	mesh.collision_layer = REFERENCE
	add_child_autofree(mesh)


## A ray `length` m long (across the ground) over the block, from
## 0.3 to 3 m above the ground to anywhere near it; empty when it would leave.
func _ray(rng: RandomNumberGenerator, length: float) -> PackedVector3Array:
	var block: Rect2 = Rect2(CORNER, Vector2(SIZE, SIZE)).grow(-1.0)
	var from: Vector2 = Vector2(
		rng.randf_range(block.position.x, block.end.x),
		rng.randf_range(block.position.y, block.end.y)
	)
	var to: Vector2 = from + Vector2.from_angle(rng.randf() * TAU) * length
	if not block.has_point(to):
		return []
	return [
		Vector3(from.x, _ground.ground_height(from.x, from.y) + rng.randf_range(0.3, 3.0), from.y),
		Vector3(to.x, _ground.ground_height(to.x, to.y) + rng.randf_range(-1.0, 3.0), to.y),
	]


## Casts rays of every length at the block and counts those WorldRay judges
## otherwise than the engine does the reference mesh.
func _count_wrong(count: int) -> int:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var wrong: int = 0
	var hits: int = 0
	for ray: int in count:
		var points: PackedVector3Array = _ray(rng, [14.0, 28.0, 60.0, 150.0][ray % 4])
		if points.is_empty():
			continue
		var expected: Dictionary = _space.intersect_ray(
			PhysicsRayQueryParameters3D.create(points[0], points[1], REFERENCE)
		)
		var found: Dictionary = WorldRay.cast(_space, points[0], points[1])
		if expected.is_empty() != found.is_empty():
			wrong += 1
		elif not expected.is_empty():
			hits += 1
			var apart: float = (expected["position"] as Vector3).distance_to(found["position"])
			wrong += 1 if apart > 0.02 else 0
	gut.p("%d rays met the ground" % hits)
	assert_gt(hits, count / 12, "enough rays met the ground to judge by")
	return wrong


func test_no_long_ray_misses_a_hill_that_is_loaded() -> void:
	_add_reference()
	for x: int in 3:
		for z: int in 3:
			_load_chunk(FIRST + Vector2i(x, z))
	_stream()
	await wait_physics_frames(2)
	assert_eq(_count_wrong(4000), 0)


func test_ground_that_is_not_loaded_stops_a_ray_just_the_same() -> void:
	# A chequerboard of loaded and missing chunks: rays cross from one to the
	# other everywhere.
	_add_reference()
	for x: int in 3:
		for z: int in 3:
			if (x + z) % 2 == 0:
				_load_chunk(FIRST + Vector2i(x, z))
	_stream()
	await wait_physics_frames(2)
	assert_eq(_count_wrong(4000), 0)


func test_without_streamed_ground_only_the_scene_is_in_the_way() -> void:
	var high: Vector3 = Vector3(700.0, 200.0, 700.0)
	assert_true(WorldRay.cast(_space, high, high + Vector3.DOWN * 400.0).is_empty())


func test_a_hit_on_missing_ground_says_what_an_engine_hit_would() -> void:
	WorldOrigin.update_origin(Vector3(690.0, 0.0, 700.0))
	_stream()
	var at: Vector3 = Vector3(700.3, 0.0, 710.8)
	at.y = _ground.ground_height(at.x, at.z)
	var above: Vector3 = WorldOrigin.to_local(at) + Vector3.UP * 3.0
	var hit: Dictionary = WorldRay.cast(_space, above, above + Vector3.DOWN * 6.0)
	assert_almost_eq(hit["position"] as Vector3, WorldOrigin.to_local(at), Vector3.ONE * 0.01)
	var normal: Vector3 = _ground.ground_normal(at.x, at.z)
	assert_almost_eq(hit["normal"] as Vector3, normal, Vector3.ONE * 0.001)
	assert_eq(hit["collider"], self)
	assert_eq(hit["collider_id"], get_instance_id())
	_load_chunk(TerrainSettings.chunk_at(at.x, at.z))
	await wait_physics_frames(2)
	var loaded: Dictionary = WorldRay.cast(_space, above, above + Vector3.DOWN * 6.0)
	assert_true(loaded["collider"] is StaticBody3D, "loaded, the chunk itself is hit")
	assert_almost_eq(loaded["position"] as Vector3, hit["position"], Vector3.ONE * 0.01)
	assert_almost_eq(loaded["normal"] as Vector3, normal, Vector3.ONE * 0.001)
	assert_eq(loaded.keys().size(), hit.keys().size(), "the same facts either way")
	for key: String in loaded:
		assert_true(hit.has(key), key)


func test_the_nearer_of_a_wall_and_a_missing_hill_is_met() -> void:
	_stream()
	var from: Vector3 = Vector3(700.0, 0.0, 700.0)
	from.y = _ground.ground_height(from.x, from.z) + 60.0
	var wall: StaticBody3D = SoundFixtures.wall(0.0)
	add_child_autofree(wall)
	wall.position = from + Vector3.FORWARD * 30.0
	await wait_physics_frames(2)
	var level: Dictionary = WorldRay.cast(_space, from, from + Vector3.FORWARD * 100.0)
	assert_eq(level["collider"], wall)
	var steep: Dictionary = WorldRay.cast(_space, from, from + Vector3(0.0, -200.0, -20.0))
	assert_eq(steep["collider"], self, "the ground is nearer that way")


func test_missing_ground_is_not_there_for_a_ray_that_asks_only_for_bodies() -> void:
	_stream()
	var high: Vector3 = Vector3(700.0, 200.0, 700.0)
	var low: Vector3 = high + Vector3.DOWN * 400.0
	assert_true(WorldRay.cast(_space, high, low, PhysicsLayers.HITBOX).is_empty())
	assert_true(WorldRay.is_blocked(_space, high, low))


func test_the_pad_is_never_worked_out() -> void:
	# Its ground is in the scene, and here the scene has none.
	var asked: Array[Vector2i] = []
	WorldRay.far_ground = FarGround.new(_ground, self, func(coord: Vector2i) -> bool:
		asked.append(coord)
		return false)
	assert_false(WorldRay.is_blocked(_space, Vector3(0, 5, 0), Vector3(100, -5, 60)))
	assert_false(WorldRay.is_blocked(_space, Vector3(0, 5, 0), Vector3(0, -5, 0)))
	assert_eq(asked.size(), 0)
	assert_true(WorldRay.is_blocked(_space, Vector3(0, 60, 0), Vector3(400, -60, 0)), "off it")
	assert_false(asked.has(Vector2i(1, 0)), "the last chunk of the pad")
	assert_true(asked.has(Vector2i(2, 0)), "the first past it")


func test_a_ray_goes_through_what_it_is_told_to_and_meets_areas_only_if_asked() -> void:
	var near: StaticBody3D = SoundFixtures.wall(-20.0)
	var far: StaticBody3D = SoundFixtures.wall(-40.0)
	var area: Area3D = Area3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	area.add_child(shape)
	area.collision_layer = PhysicsLayers.HITBOX
	area.position = Vector3(0.0, 0.0, -30.0)
	for node: Node3D in [near, far, area]:
		add_child_autofree(node)
	await wait_physics_frames(2)
	var to: Vector3 = Vector3(0.0, 0.0, -60.0)
	var mask: int = PhysicsLayers.HITSCAN_MASK
	var through: Array[RID] = [near.get_rid()]
	assert_eq(WorldRay.cast(_space, Vector3.ZERO, to, mask, [], true)["collider"], near)
	assert_eq(WorldRay.cast(_space, Vector3.ZERO, to, mask, through, true)["collider"], area)
	assert_eq(WorldRay.cast(_space, Vector3.ZERO, to, mask, through)["collider"], far)
	assert_eq(WorldRay.cast(_space, Vector3.ZERO, to)["collider"], near, "nothing is remembered")


func test_a_round_stops_at_a_hill_nobody_has_loaded() -> void:
	_stream()
	var from: Vector3 = Vector3(700.0, 0.0, 700.0)
	from.y = _ground.ground_height(from.x, from.z) + 1.0
	var hit: HitscanResult = Hitscan.cast(_space, from, Vector3(0.0, -0.2, 1.0), 400.0)
	assert_true(hit.did_hit)
	assert_eq(hit.collider, self)
	var end: Vector3 = hit.end_position
	assert_almost_eq(end.y, _ground.ground_height(end.x, end.z), 0.01)
