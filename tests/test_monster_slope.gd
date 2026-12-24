extends StreamingCase
## A monster's body lies along the ground it stands on (MonsterSlope): level
## on the flat and off the land, along the hill on it, the same on every
## peer; and its hitboxes, bite and drawn body go together there.

const MONSTER_SCENE: PackedScene = preload("res://src/enemies/monster.tscn")
## Its back may be off the ground's own normal by this much, radians: the
## ground is not even.
const NEAR: float = 0.16
## A hill of 20 degrees and one of 30, canonical, seed 77 (SlopeGround).
const HILL: Vector2 = Vector2(1080.0, -408.0)
const STEEP: Vector2 = Vector2(312.0, 1488.0)

var pose: MonsterPoseSettings
var slope: MonsterSlope
var monster: Monster


func before_each() -> void:
	super()
	pose = MonsterFixtures.ashmaw().pose
	slope = MonsterSlope.new(pose)


func after_each() -> void:
	if is_instance_valid(monster):
		monster.free()
	super()


func test_it_stands_level_in_the_arena_and_where_there_is_no_ground() -> void:
	assert_eq(slope.basis_at(_at(HILL), 0.4), Basis.IDENTITY, "no ground there is")
	stream()
	for at: Vector3 in [Vector3.ZERO, Vector3(-120.0, 0.0, 100.0), Vector3(40.0, 3.0, -160.0)]:
		assert_eq(slope.basis_at(at, 1.1), Basis.IDENTITY, "exactly level at %s" % at)


func test_it_lies_along_the_hill_whichever_way_it_faces() -> void:
	stream()
	var at: Vector3 = _at(HILL)
	var up: Vector3 = SlopeGround.look_at(manager.generator, HILL).up
	for turn: float in [0.0, 0.5 * PI, PI, 1.5 * PI, 0.7]:
		var yaw: float = MonsterMotor.yaw_of(up) + turn
		# Its spine along the ground, and with all of the lean its back too.
		var ahead: Vector3 = Basis(Vector3.UP, yaw) * slope.basis_at(at, yaw) * Vector3.FORWARD
		var along: Vector3 = MonsterMotor.forward_of(yaw)
		var climb: float = _height(at + along * 0.45) - _height(at - along * 0.6)
		assert_almost_eq(ahead.y, sin(atan(climb / 1.05)), 0.02, "turned %.2f" % turn)
		var back: Vector3 = Basis(Vector3.UP, yaw) * slope.basis_at(at, yaw, 1.0) * Vector3.UP
		assert_lt(back.angle_to(manager.ground_normal(at)), NEAR, "its back at %.2f" % turn)


func test_it_leans_only_part_of_the_way_over_to_the_side() -> void:
	stream()
	var at: Vector3 = _at(HILL)
	var up: Vector3 = SlopeGround.look_at(manager.generator, HILL).up
	var yaw: float = MonsterMotor.yaw_of(up) + 0.5 * PI
	var over: float = slope.basis_at(at, yaw, 1.0).y.angle_to(Vector3.UP)
	assert_almost_eq(
		slope.basis_at(at, yaw).y.angle_to(Vector3.UP), over * pose.slope_side_share, 0.02
	)


func test_on_a_floor_over_the_hill_it_stands_level() -> void:
	stream()
	var at: Vector3 = _at(HILL)
	assert_eq(slope.basis_at(at + Vector3.UP * pose.slope_leaves_by, 0.3), Basis.IDENTITY)
	var part: float = slope.basis_at(at + Vector3.UP * 0.35, 0.3).get_rotation_quaternion().get_angle()
	var all: float = slope.basis_at(at, 0.3).get_rotation_quaternion().get_angle()
	assert_between(part, 0.2 * all, 0.8 * all, "and it comes level bit by bit")


func test_every_peer_leans_it_the_same_wherever_its_own_origin_is() -> void:
	stream()
	var at: Vector3 = _at(STEEP)
	var here: Basis = slope.basis_at(at, 0.9)
	WorldOrigin.update_origin(at)
	assert_eq(MonsterSlope.new(pose).basis_at(at, 0.9), here)


func test_hitboxes_bite_and_drawn_body_go_together_on_a_steep_hill() -> void:
	monster = await _standing(STEEP)
	assert_ne(monster.tilt, Basis.IDENTITY)
	var figure: MonsterFigure = monster.get_node(^"Figure")
	var turn: Basis = monster.global_transform.basis * monster.tilt
	assert_almost_eq(figure.global_transform.basis.y, turn.y, Vector3.ONE * 0.001)
	monster.set_state(MonsterStateId.Id.STRIKE, Vector3.FORWARD, MonsterFixtures.LUNGE)
	monster.pose_hitboxes(monster.pose_time)
	var head: Vector3 = monster.hitboxes.get_hitbox(MonsterPose.HEAD).global_position
	var bite: Vector3 = BiteReach.head(
		monster.archetype, MonsterFixtures.LUNGE, monster.get_world_position(),
		monster.global_rotation.y, 0.0, Vector3.FORWARD,
		monster.pose_time - monster.state_started_at, monster.tilt
	)
	assert_lt(head.distance_to(WorldOrigin.to_local(bite)), 0.02, "its jaws start at its head")
	# Every hitbox is as clear of the hill as it is of a floor.
	for slot: int in MonsterPose.COUNT:
		var hitbox: Hitbox = monster.hitboxes.get_hitbox(slot)
		var centre: Vector3 = WorldOrigin.to_world(hitbox.global_position)
		var off: float = centre.y - manager.ground_height(centre)
		assert_gt(off * manager.ground_normal(centre).y, hitbox.radius + 0.15, hitbox.name)


func test_it_climbs_and_comes_down_a_steep_hill_at_its_pace_on_its_feet() -> void:
	monster = await _standing(STEEP)
	var up: Vector3 = SlopeGround.look_at(manager.generator, STEEP).up
	for way: Vector3 in [up, -up]:
		await _go(way, 4.0, 1.2)
		var from: Vector3 = monster.get_world_position()
		var worst: float = await _go(way, 4.0, 0.6)
		var gone: Vector3 = monster.get_world_position() - from
		assert_gt(Vector2(gone.x, gone.z).length(), 2.2, "it keeps going")
		assert_lt(worst, 0.05, "with its feet on the ground")


func _at(place: Vector2) -> Vector3:
	return Vector3(place.x, GroundFixtures.ground(SEED).ground_height(place.x, place.y), place.y)


func _height(at: Vector3) -> float:
	return manager.generator.height_at(at.x, at.z)


## A monster that only goes where it is driven, at rest at `place`.
func _standing(place: Vector2) -> Monster:
	var at: Vector3 = _at(place)
	stream()
	GameState.set_player_position(LOCAL, at)
	WorldOrigin.update_origin(at)
	settle()
	var made: Monster = MONSTER_SCENE.instantiate()
	made.prepare(5001, MonsterKinds.ASHMAW, -1, false, Combat.enemies)
	add_child(made)
	made.get_node(^"Brain").process_mode = Node.PROCESS_MODE_DISABLED
	made.global_position = WorldOrigin.to_local(at)
	await wait_physics_frames(20)
	await wait_process_frames(2)
	return made


## Drives it `way` at `speed` for `seconds`; returns how far off the ground
## its root ever was, m.
func _go(way: Vector3, speed: float, seconds: float) -> float:
	var worst: float = 0.0
	for tick: int in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		monster.drive(way * speed, MonsterMotor.yaw_of(way), get_physics_process_delta_time())
		var at: Vector3 = monster.get_world_position()
		worst = maxf(worst, absf(at.y - manager.ground_height(at)))
	return worst
