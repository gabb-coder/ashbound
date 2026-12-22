extends GutTest
## A NavBaker's life on a small yard of its own: with nothing to bake it
## looks a set number of ticks, then gives up for good (and says so once);
## taken out of the tree it lets its map go, and put back it can bake again.

const SETTINGS: NavBakeSettings = preload("res://src/world/default_nav_bake.tres")
const YARD_BOUNDS: AABB = AABB(Vector3(-8.0, -2.0, -8.0), Vector3(16.0, 6.0, 16.0))
const YARD_FLOOR_SIZE: Vector3 = Vector3(12.0, 1.0, 12.0)
## A point on the yard's floor, canonical.
const ON_FLOOR: Vector3 = Vector3(1.0, 0.0, 2.0)
## A test stops waiting for a bake after this many physics frames.
const FRAME_LIMIT: int = 300
## How far across the ground's nearest point may lie from a point above it, m.
const ON_GROUND: float = 0.01


func before_each() -> void:
	WorldOrigin.reset()


func _baker() -> NavBaker:
	var baker: NavBaker = NavBaker.new()
	add_child_autofree(baker)
	return baker


## A yard whose floor collides on WORLD when `solid`, and not at all
## otherwise.
func _yard(solid: bool) -> Node3D:
	var yard: Node3D = Node3D.new()
	var floor_box: CSGBox3D = CSGBox3D.new()
	floor_box.size = YARD_FLOOR_SIZE
	floor_box.position = Vector3.DOWN * YARD_FLOOR_SIZE.y * 0.5
	floor_box.use_collision = solid
	floor_box.collision_layer = PhysicsLayers.WORLD
	yard.add_child(floor_box)
	add_child_autofree(yard)
	return yard


func _until_ready(baker: NavBaker) -> bool:
	for frame: int in FRAME_LIMIT:
		if baker.is_ready():
			return true
		await wait_physics_frames(1)
	return baker.is_ready()


func test_with_nothing_to_bake_it_looks_its_retries_then_gives_up() -> void:
	var baker: NavBaker = _baker()
	baker.start(_yard(false), YARD_BOUNDS)
	await wait_physics_frames(SETTINGS.max_source_retries - 1)
	assert_eq(baker._phase, NavBaker.Phase.COLLECTING, "still looking")
	await wait_physics_frames(2)
	assert_eq(baker._phase, NavBaker.Phase.FAILED, "then gives up")
	assert_false(baker.is_ready())
	assert_eq(baker.closest_point(ON_FLOOR), NavBaker.NO_POINT, "and answers nothing")


func test_put_back_in_the_tree_it_can_bake_again() -> void:
	var baker: NavBaker = _baker()
	baker.start(_yard(true), YARD_BOUNDS)
	assert_true(await _until_ready(baker), "baked")
	remove_child(baker)
	assert_eq(baker._phase, NavBaker.Phase.STOPPED, "its map let go")
	add_child(baker)
	assert_false(baker.is_ready(), "nothing to answer from yet")
	baker.start(_yard(true), YARD_BOUNDS)
	assert_true(await _until_ready(baker), "baked again")
	var nearest: Vector3 = baker.closest_point(ON_FLOOR)
	var across: Vector2 = Vector2(nearest.x - ON_FLOOR.x, nearest.z - ON_FLOOR.z)
	assert_lt(across.length(), ON_GROUND, "it answers from the new map")
