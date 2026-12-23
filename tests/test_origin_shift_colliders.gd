extends GutTest
## On the very tick the local origin moves, a ray meets the world where it
## now is. A player who crosses the threshold fires later in the same tick.

const SHIFT: Vector3 = Vector3(600.0, 0.0, 0.0)
const AT: Vector3 = Vector3(610.0, 0.0, 0.0)

var _space: PhysicsDirectSpaceState3D
var _place: Node3D


func before_each() -> void:
	WorldOrigin.reset()
	_space = get_tree().root.find_world_3d().direct_space_state
	_place = Node3D.new()
	_place.add_child(OriginShiftFollower.new())
	add_child_autofree(_place)


func after_each() -> void:
	WorldOrigin.reset()


## What a ray straight down through `point` (local) meets.
func _below(point: Vector3, mask: int = PhysicsLayers.HITSCAN_MASK) -> Object:
	var hit: Dictionary = WorldRay.cast(
		_space, point + Vector3.UP * 20.0, point + Vector3.DOWN * 20.0,
		mask, [], true
	)
	return hit.get("collider")


func _check(collider: Node3D) -> void:
	await wait_physics_frames(2)
	assert_eq(_below(AT), collider, "where it was put")
	assert_true(WorldOrigin.update_origin(SHIFT))
	assert_eq(_below(AT - SHIFT), collider, "where it now is, in the same tick")
	assert_null(_below(AT), "and no longer where it was")


func test_a_static_body_deep_in_the_scene() -> void:
	var group: Node3D = Node3D.new()
	_place.add_child(group)
	var wall: StaticBody3D = SoundFixtures.wall(0.0)
	wall.position = AT
	group.add_child(wall)
	await _check(wall)


func test_a_height_map() -> void:
	var ground: TerrainGenerator = GroundFixtures.ground()
	var chunk: StaticBody3D = GroundFixtures.height_map(ground, Vector2i(576, 0), 64)
	_place.add_child(chunk)
	await _check(chunk)


func test_a_block_of_the_level() -> void:
	var block: CSGBox3D = CSGBox3D.new()
	block.size = Vector3.ONE * 4.0
	block.use_collision = true
	block.collision_layer = PhysicsLayers.WORLD
	block.position = AT
	_place.add_child(block)
	await _check(block)


func test_a_hitbox_area() -> void:
	var area: Area3D = Area3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	area.add_child(shape)
	area.collision_layer = PhysicsLayers.HITBOX
	area.position = AT
	_place.add_child(area)
	await _check(area)


func _character() -> CharacterBody3D:
	var body: CharacterBody3D = CharacterBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	body.add_child(shape)
	body.collision_layer = PhysicsLayers.PLAYER_BODY
	body.position = AT
	_place.add_child(body)
	return body


## The engine would otherwise sweep it over the whole shift at the next tick.
func test_a_character() -> void:
	var body: CharacterBody3D = _character()
	await wait_physics_frames(2)
	assert_eq(_below(AT, PhysicsLayers.PLAYER_BODY), body, "where it was put")
	WorldOrigin.update_origin(SHIFT)
	assert_eq(_below(AT - SHIFT, PhysicsLayers.PLAYER_BODY), body, "in the same tick")
	assert_null(_below(AT, PhysicsLayers.PLAYER_BODY), "and no longer where it was")
	await wait_physics_frames(2)
	assert_eq(_below(AT - SHIFT, PhysicsLayers.PLAYER_BODY), body, "still there after it")


func test_a_character_put_elsewhere_still_collides_and_moves() -> void:
	var body: CharacterBody3D = _character()
	var wall: StaticBody3D = SoundFixtures.wall(0.0)
	_place.add_child(wall)
	await wait_physics_frames(2)
	body.global_position = Vector3(0.0, 0.0, 3.0)
	BodyPlacement.settle(body)
	assert_eq(_below(body.global_position, PhysicsLayers.PLAYER_BODY), body)
	var hit: KinematicCollision3D = body.move_and_collide(Vector3(0.0, 0.0, -6.0))
	assert_not_null(hit, "the wall stops it")
	await wait_physics_frames(2)
	assert_eq(_below(body.global_position, PhysicsLayers.PLAYER_BODY), body, "and it is there")
