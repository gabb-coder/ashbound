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
func _below(point: Vector3) -> Object:
	var hit: Dictionary = WorldRay.cast(
		_space, point + Vector3.UP * 20.0, point + Vector3.DOWN * 20.0,
		PhysicsLayers.HITSCAN_MASK, [], true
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
