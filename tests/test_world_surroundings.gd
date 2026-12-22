extends MovementCase
## What the host finds round a place a player reports being at.

const CRATE: Vector3 = Vector3(0.0, 1.5, -8.0)
const TOP: float = 3.0


func before_each() -> void:
	super()
	stream()
	add_pad()
	add_obstacle(CRATE, Vector3(2.0, TOP, 2.0))
	await ticks(2)


func test_what_holds_a_player_up() -> void:
	assert_true(surroundings.is_held_up(Vector3(0.0, TOP, -8.0), 0.4), "in the middle")
	assert_true(surroundings.is_held_up(Vector3(1.35, TOP, -8.0), 0.4), "by its edge")
	assert_true(surroundings.is_held_up(Vector3(0.0, TOP - 0.2, -6.55), 0.4), "hung on it")
	assert_false(surroundings.is_held_up(Vector3(0.0, TOP + 1.0, -8.0), 0.4), "over it")
	assert_true(surroundings.is_held_up(Vector3(0.0, TOP + 1.0, -8.0), 1.5))
	assert_false(surroundings.is_held_up(Vector3(3.0, TOP, -8.0), 0.4), "beside it")


func test_what_stands_there_is_found_wherever_the_origin_is() -> void:
	WorldOrigin.update_origin(Vector3(900.0, 0.0, 0.0))
	assert_ne(WorldOrigin.offset, Vector3i.ZERO)
	await ticks(2)
	assert_true(surroundings.is_held_up(Vector3(0.0, TOP, -8.0), 0.4))
	assert_false(surroundings.is_held_up(Vector3(3.0, TOP, -8.0), 0.4))


func test_a_monster_near_by() -> void:
	var monster: CharacterBody3D = CharacterBody3D.new()
	monster.collision_layer = PhysicsLayers.ENEMY_BODY
	monster.add_child(CollisionShape3D.new())
	(monster.get_child(0) as CollisionShape3D).shape = CapsuleShape3D.new()
	add_child_autofree(monster)
	monster.global_position = Vector3(20.0, 1.0, 0.0)
	await ticks(2)
	assert_true(surroundings.is_near_monster(Vector3(17.0, 0.0, 0.0)))
	assert_false(surroundings.is_near_monster(Vector3(10.0, 0.0, 0.0)))


## On the tick the origin moves, the engine can have bodies where they were.
func test_nobody_is_blamed_by_what_is_found_while_the_origin_moves() -> void:
	var in_the_air: Vector3 = Vector3(10.0, 5.0, 0.0)
	EventBus.world_origin_shifted.emit(Vector3.ZERO)
	assert_true(surroundings.is_near_monster(in_the_air))
	assert_true(surroundings.is_held_up(in_the_air, 0.4))
	await ticks(3)
	assert_false(surroundings.is_near_monster(in_the_air))
	assert_false(surroundings.is_held_up(in_the_air, 0.4))


func test_the_ground_and_the_end_of_the_world() -> void:
	var far: Vector3 = on_ground(FAR)
	assert_almost_eq(surroundings.ground_height(far), far.y, 0.01)
	var rim: float = GroundFixtures.SETTINGS.rim_end
	assert_true(surroundings.is_in_world(Vector3(rim - 1.0, 0.0, 0.0)))
	assert_false(surroundings.is_in_world(Vector3(rim, 0.0, rim)))


func test_without_streamed_ground_nothing_is_held_against_anyone() -> void:
	manager.free()
	var anywhere: Vector3 = Vector3(9e4, 500.0, 0.0)
	assert_true(surroundings.is_in_world(anywhere))
	assert_eq(surroundings.ground_height(anywhere), -INF)
	assert_true(surroundings.is_held_up(anywhere, 0.4))
