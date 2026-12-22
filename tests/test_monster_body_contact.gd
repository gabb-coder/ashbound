extends GutTest
## A host monster's body against what stops it. Driven into a wall it keeps
## standing on the ground, whether that ground is a box or one sandbox-wide
## CSG slab (a trimesh of two huge triangles a face); and a corpse lies
## where it fell while a living packmate walks into it: it meets only the
## world from its death, so the living never push it about.

const MONSTER_SCENE: PackedScene = preload("res://src/enemies/monster.tscn")
const FIRST_ID: int = 7 << 40
## The sandbox's ground is one CSGBox3D this wide and 1 m deep, m.
const SANDBOX_GROUND: float = 8192.0
const BOX_GROUND: float = 80.0
## A wall ahead of the monster: where it stands and its size, m.
const WALL_AT: Vector3 = Vector3(0.0, 1.5, -10.5)
const WALL_SIZE: Vector3 = Vector3(16.0, 3.0, 1.0)
## Where the monster starts, how fast it is driven at the wall (m/s) and for
## how long, physics ticks: long enough to reach it and press on.
const START: Vector3 = Vector3(0.0, 0.0, -4.0)
const INTO_WALL: Vector3 = Vector3(0.0, 0.0, -4.0)
const PRESS_TICKS: int = 150
## How far below the ground its root may go and still be standing, m.
const STANDING: float = 0.05
## Ticks for CSG to build its collision, and for bodies to settle.
const BUILD_TICKS: int = 3
const SETTLE_TICKS: int = 5
## Two monsters pressed together: the middle between them (where on the
## slab a pair was seen to sink), how far either side of it each starts (m),
## how fast each is driven at the other (m/s), and for how long, ticks.
const PAIR_MIDDLE: Vector3 = Vector3(0.0, 0.0, 4.0)
const PAIR_APART: float = 2.5
const PAIR_PUSH: float = 3.0
const PAIR_TICKS: int = 180
## A corpse and a packmate walking into it from behind: where each starts,
## the packmate's walk (m/s) and for how long, ticks.
const CORPSE_AT: Vector3 = Vector3(0.0, 0.0, 10.0)
const WALKER_AT: Vector3 = Vector3(0.0, 0.0, 14.0)
const WALK: Vector3 = Vector3(0.0, 0.0, -2.0)
const WALK_TICKS: int = 300
const KILLING_BLOW: float = 999.0
## How far a corpse may be moved by a packmate walking into it, m.
const LIES_STILL: float = 0.05

var _world: Node3D
var _made: int = 0


func before_each() -> void:
	WorldOrigin.reset()
	_world = Node3D.new()
	add_child_autofree(_world)


func test_driven_into_a_wall_on_box_ground_it_stays_standing() -> void:
	_box(Vector3.DOWN * 0.5, Vector3(BOX_GROUND, 1.0, BOX_GROUND))
	_box(WALL_AT, WALL_SIZE)
	await wait_physics_frames(BUILD_TICKS)
	await _assert_stands_against_the_wall()


func test_driven_into_a_wall_on_sandbox_wide_ground_it_stays_standing() -> void:
	_csg(Vector3.DOWN * 0.5, Vector3(SANDBOX_GROUND, 1.0, SANDBOX_GROUND))
	_csg(WALL_AT, WALL_SIZE)
	await wait_physics_frames(BUILD_TICKS)
	await _assert_stands_against_the_wall()


func test_two_pressed_together_on_sandbox_wide_ground_stay_standing() -> void:
	_csg(Vector3.DOWN * 0.5, Vector3(SANDBOX_GROUND, 1.0, SANDBOX_GROUND))
	await wait_physics_frames(BUILD_TICKS)
	var pair: Array[Monster] = [
		_monster(PAIR_MIDDLE + Vector3.LEFT * PAIR_APART),
		_monster(PAIR_MIDDLE + Vector3.RIGHT * PAIR_APART),
	]
	_drive(pair[0], Vector3.RIGHT * PAIR_PUSH)
	_drive(pair[1], Vector3.LEFT * PAIR_PUSH)
	var lowest: float = INF
	for tick: int in PAIR_TICKS:
		await wait_physics_frames(1)
		lowest = minf(lowest, minf(pair[0].global_position.y, pair[1].global_position.y))
	assert_lt(pair[0].global_position.x, pair[1].global_position.x, "they met, not passed")
	assert_gt(lowest, -STANDING, "neither sank into the ground")


func test_a_corpse_lies_where_it_fell_as_a_packmate_walks_into_it() -> void:
	_box(Vector3.DOWN * 0.5, Vector3(BOX_GROUND, 1.0, BOX_GROUND))
	var corpse: Monster = _monster(CORPSE_AT)
	var walker: Monster = _monster(WALKER_AT)
	await wait_physics_frames(SETTLE_TICKS)
	corpse.damageable.take_hit(KILLING_BLOW, &"body", Vector3.FORWARD, 0.0)
	assert_eq(corpse.state, MonsterStateId.Id.DEAD, "dead")
	assert_eq(corpse.collision_mask, PhysicsLayers.WORLD, "it meets only the world")
	var fell_at: Vector3 = corpse.global_position
	_drive(walker, WALK)
	await wait_physics_frames(WALK_TICKS)
	assert_lt(walker.global_position.z, CORPSE_AT.z, "the packmate walked through it")
	var moved: Vector3 = corpse.global_position - fell_at
	assert_lt(Vector2(moved.x, moved.z).length(), LIES_STILL, "it lies where it fell")


func _assert_stands_against_the_wall() -> void:
	var monster: Monster = _monster(START)
	_drive(monster, INTO_WALL)
	var lowest: float = INF
	for tick: int in PRESS_TICKS:
		await wait_physics_frames(1)
		lowest = minf(lowest, monster.global_position.y)
	assert_true(monster.is_on_wall(), "it reached the wall")
	assert_gt(lowest, -STANDING, "it never sank into the ground")


func _monster(at: Vector3) -> Monster:
	var monster: Monster = MONSTER_SCENE.instantiate()
	_made += 1
	monster.prepare(FIRST_ID + _made, &"ashmaw", -1, false, Combat.enemies)
	monster.position = at
	_world.add_child(monster)
	return monster


func _drive(monster: Monster, velocity: Vector3) -> void:
	monster.thinking.connect(func(delta: float) -> void:
		monster.drive(velocity, MonsterMotor.yaw_of(velocity), delta))


func _csg(at: Vector3, size: Vector3) -> void:
	var box: CSGBox3D = CSGBox3D.new()
	box.size = size
	box.use_collision = true
	box.collision_layer = PhysicsLayers.WORLD
	box.position = at
	_world.add_child(box)


func _box(at: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	body.position = at
	_world.add_child(body)
