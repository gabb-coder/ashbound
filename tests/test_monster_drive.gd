extends GutTest
## How the host's monster moves: it stands on its leg and falls under its
## gravity, drive() moves it exactly as MonsterMotor says (built speed, shed
## speed, limited turns, its rotation the motor's facing), left alone it
## brakes to a stand, and travel() carries the strike's lunge its authored
## distance. Its leg steps it up low ledges, and no other body ever meets it.

const MONSTER_SCENE: PackedScene = preload("res://src/enemies/monster.tscn")
## Where it stands, canonical, with the local origin moved off the canonical
## one, and which way it faces, yaw in radians.
const STAND_AT: Vector3 = Vector3(604.0, 0.0, -598.0)
const SHIFTED_ORIGIN: Vector3i = Vector3i(600, 0, -600)
const FACING: float = 0.7
## How high above the ground it is dropped for the fall, m.
const DROP_HEIGHT: float = 1.0
const SETTLE_FRAMES: int = 10
## Long enough to reach a run and to stop from one, ticks.
const RUN_FRAMES: int = 90
## How fast it is set going before it is left alone, m/s.
const COASTING_SPEED: float = 4.0
## Where speeds, yaws and heights may differ: float rounding.
const EXACT: float = 0.001
## How close to the ground the leg holds it, m.
const STANDING: float = 0.01
## How far a lunge may land from its authored distance, m.
const LANDING: float = 0.02
## Network ids for monsters made here, clear of EnemySync's.
const FIRST_ID: int = 3 << 40
## Ledge heights its leg climbs, and one it does not (E11), m.
const LOW_LEDGES: Array[float] = [0.25, 0.5]
const HIGH_LEDGE: float = 1.0
## Each ledge starts this far ahead of its monster, runs this far on and is
## this wide, and the lanes are this far apart, m.
const LEDGE_AHEAD: float = 2.0
const LEDGE_SIZE: Vector2 = Vector2(6.0, 3.0)
const LANE_SPACING: float = 6.0
## How fast it walks at its ledge, m/s, and for how long, ticks.
const WALK_SPEED: float = 2.0
const WALK_FRAMES: int = 150
## How high it stands on a ledge it climbed, m.
const ON_LEDGE: float = 0.05
## A ball under its belly, where only its leg is: its height above the
## ground and radius, m.
const BELLY_PROBE: Vector2 = Vector2(0.2, 0.1)

var _world: Node3D
var _made: int = 0


func before_each() -> void:
	WorldOrigin.offset = SHIFTED_ORIGIN
	_world = Node3D.new()
	add_child_autofree(_world)
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = PhysicsLayers.WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	shape.shape = box
	floor_body.add_child(shape)
	# Placed before it enters, as a monster is: a body's later moves wait for
	# the next step, and a monster made before then would stand in it.
	floor_body.position = WorldOrigin.to_local(STAND_AT + Vector3.DOWN * 0.5)
	_world.add_child(floor_body)


func after_each() -> void:
	WorldOrigin.reset()


func _monster(at: Vector3 = STAND_AT) -> Monster:
	var monster: Monster = MONSTER_SCENE.instantiate()
	_made += 1
	monster.prepare(FIRST_ID + _made, &"ashmaw", -1, false, Combat.enemies)
	# Placed before it enters: a body's later moves wait for the next step.
	monster.transform = Transform3D(Basis(Vector3.UP, FACING), WorldOrigin.to_local(at))
	_world.add_child(monster)
	return monster


func _flat_speed(velocity: Vector3) -> float:
	return Vector2(velocity.x, velocity.z).length()


func test_it_stands_on_its_leg() -> void:
	var monster: Monster = _monster()
	await wait_physics_frames(SETTLE_FRAMES)
	assert_true(monster.is_on_floor(), "standing")
	assert_almost_eq(monster.get_world_position().y, STAND_AT.y, STANDING, "on the ground")
	assert_almost_eq(monster.global_rotation.y, FACING, EXACT, "facing as placed")


## Its leg holds it up only in its own move: no other body, a monster's leg
## included, ever meets it, so no two legs (rays) are tested against each
## other, which the engine does not support and warns about.
func test_nothing_else_ever_meets_its_leg() -> void:
	var monster: Monster = _monster()
	await wait_physics_frames(SETTLE_FRAMES)
	assert_true(monster.is_on_floor(), "it stands on it")
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = BELLY_PROBE.y
	var probe: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	probe.shape = ball
	probe.transform = Transform3D(Basis(), monster.global_position + Vector3.UP * BELLY_PROBE.x)
	probe.collision_mask = PhysicsLayers.ENEMY_BODY
	var space: PhysicsDirectSpaceState3D = monster.get_world_3d().direct_space_state
	assert_eq(space.intersect_shape(probe), [], "under its belly, nothing")


func test_its_leg_steps_it_up_low_ledges_and_not_a_high_one() -> void:
	var heights: Array[float] = LOW_LEDGES.duplicate()
	heights.append(HIGH_LEDGE)
	var forward: Vector3 = MonsterMotor.forward_of(FACING)
	var side: Vector3 = MonsterMotor.forward_of(FACING + PI * 0.5)
	var starts: PackedVector3Array = PackedVector3Array()
	var walkers: Array[Monster] = []
	for lane: int in heights.size():
		starts.append(STAND_AT + side * LANE_SPACING * (lane - 1))
		_ledge(starts[lane] + forward * (LEDGE_AHEAD + LEDGE_SIZE.x * 0.5), heights[lane])
		var walker: Monster = _monster(starts[lane])
		walker.thinking.connect(func(delta: float) -> void:
			walker.drive(forward * WALK_SPEED, FACING, delta))
		walkers.append(walker)
	await wait_physics_frames(WALK_FRAMES)
	for lane: int in heights.size():
		var walked: Vector3 = walkers[lane].get_world_position() - starts[lane]
		var on: float = walked.dot(forward)
		if heights[lane] < HIGH_LEDGE:
			assert_almost_eq(walked.y, heights[lane], ON_LEDGE, "up the %.2f m ledge" % heights[lane])
			assert_gt(on, LEDGE_AHEAD, "and on along it")
		else:
			assert_almost_eq(walked.y, 0.0, ON_LEDGE, "not up the %.2f m one" % heights[lane])
			assert_lt(on, LEDGE_AHEAD, "stopped at it")


## A ledge `height` m high with its top's middle above `centre` (canonical),
## turned as the monsters face.
func _ledge(centre: Vector3, height: float) -> void:
	var ledge: StaticBody3D = StaticBody3D.new()
	ledge.collision_layer = PhysicsLayers.WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(LEDGE_SIZE.y, height, LEDGE_SIZE.x)
	shape.shape = box
	ledge.add_child(shape)
	ledge.transform = Transform3D(
		Basis(Vector3.UP, FACING), WorldOrigin.to_local(centre + Vector3.UP * height * 0.5)
	)
	_world.add_child(ledge)


func test_dropped_it_falls_under_its_gravity_and_lands() -> void:
	var monster: Monster = _monster(STAND_AT + Vector3.UP * DROP_HEIGHT)
	var fall_speeds: Array[float] = []
	monster.thinking.connect(func(_delta: float) -> void: fall_speeds.append(monster.velocity.y))
	await wait_physics_frames(3)
	var tick: float = 1.0 / Engine.physics_ticks_per_second
	assert_almost_eq(fall_speeds[2] - fall_speeds[1], -monster.archetype.gravity * tick, EXACT)
	await wait_physics_frames(RUN_FRAMES)
	assert_true(monster.is_on_floor(), "landed")
	assert_almost_eq(monster.get_world_position().y, STAND_AT.y, STANDING, "on the ground")


func test_drive_moves_it_as_its_motor_says() -> void:
	var monster: Monster = _monster()
	await wait_physics_frames(SETTLE_FRAMES)
	var archetype: MonsterArchetype = monster.archetype
	var reference: MonsterMotor = MonsterMotor.new(archetype, monster.motor.facing)
	# A run off to the side and back the other way: it turns, builds speed and
	# sheds it.
	var wish_yaw: float = FACING + PI * 0.75
	var wish: Vector3 = MonsterMotor.forward_of(wish_yaw) * archetype.run_speed
	var worst: Dictionary[String, float] = {"speed": 0.0, "yaw": 0.0, "turn": 0.0}
	var first_speed: Array[float] = []
	var top_speed: Array[float] = [0.0]
	var brain: Callable = func(delta: float) -> void:
		var before: Vector3 = monster.velocity
		var facing_before: float = reference.facing
		var expected: Vector3 = reference.step(before, wish, wish_yaw, delta)
		monster.drive(wish, wish_yaw, delta)
		var moved: Vector3 = Vector3(monster.velocity.x, 0.0, monster.velocity.z)
		worst["speed"] = maxf(worst["speed"], moved.distance_to(expected))
		var yaw_error: float = absf(angle_difference(monster.global_rotation.y, reference.facing))
		worst["yaw"] = maxf(worst["yaw"], yaw_error)
		var turned: float = absf(angle_difference(facing_before, reference.facing)) / delta
		worst["turn"] = maxf(worst["turn"], turned)
		if first_speed.is_empty():
			first_speed.append(_flat_speed(monster.velocity))
		top_speed[0] = maxf(top_speed[0], _flat_speed(monster.velocity))
	monster.thinking.connect(brain)
	await wait_physics_frames(RUN_FRAMES)
	monster.thinking.disconnect(brain)
	var tick: float = 1.0 / Engine.physics_ticks_per_second
	assert_lt(worst["speed"], EXACT, "velocity is the motor's")
	assert_lt(worst["yaw"], EXACT, "rotation is the motor's facing")
	assert_lte(worst["turn"], archetype.turn_rate_slow * (PI / 180.0) + EXACT, "turn limited")
	assert_lte(first_speed[0], archetype.acceleration * tick + EXACT, "no instant start")
	assert_almost_eq(top_speed[0], archetype.run_speed, 0.05, "reaches a run")


func test_left_alone_it_brakes_to_a_stand() -> void:
	var monster: Monster = _monster()
	await wait_physics_frames(SETTLE_FRAMES)
	var archetype: MonsterArchetype = monster.archetype
	var speeds: Array[float] = []
	var note_speed: Callable = func(_delta: float) -> void:
		speeds.append(_flat_speed(monster.velocity))
	monster.thinking.connect(note_speed)
	monster.velocity = MonsterMotor.forward_of(FACING) * COASTING_SPEED
	var tick: float = 1.0 / Engine.physics_ticks_per_second
	var stopping_frames: int = ceili(COASTING_SPEED / archetype.braking / tick) + 2
	await wait_physics_frames(stopping_frames)
	assert_almost_eq(speeds[0], COASTING_SPEED, EXACT, "set going")
	var shed: float = COASTING_SPEED - archetype.braking * tick
	assert_almost_eq(speeds[1], shed, EXACT, "braking, not stopping")
	assert_almost_eq(_flat_speed(monster.velocity), 0.0, EXACT, "stood")
	assert_almost_eq(monster.global_rotation.y, FACING, EXACT, "still facing the same way")


func test_travel_carries_the_lunge_its_distance() -> void:
	var monster: Monster = _monster()
	await wait_physics_frames(SETTLE_FRAMES)
	var lunge: MonsterAttack = monster.archetype.get_attack(MonsterFixtures.LUNGE)
	var direction: Vector3 = MonsterMotor.forward_of(FACING)
	var start: Vector3 = monster.get_world_position()
	var into: Array[float] = [0.0]
	var brain: Callable = func(delta: float) -> void:
		var speed: float = MonsterMotor.lunge_step_speed(lunge, into[0], delta)
		monster.travel(direction * speed, delta)
		into[0] += delta
	monster.thinking.connect(brain)
	var ticks: int = ceili(lunge.travel_seconds * Engine.physics_ticks_per_second) + 1
	await wait_physics_frames(ticks)
	monster.thinking.disconnect(brain)
	var carried: Vector3 = monster.get_world_position() - start
	carried.y = 0.0
	assert_almost_eq(carried.length(), lunge.travel_distance, LANDING, "lunged its distance")
	assert_almost_eq(carried.normalized().dot(direction), 1.0, EXACT, "straight ahead")
	assert_almost_eq(monster.global_rotation.y, FACING, EXACT, "a lunge does not turn")
