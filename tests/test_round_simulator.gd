extends GutTest
## Rounds flown by a simulator stepped by hand, against a wall a known
## distance down range.

const DELTA: float = 1.0 / 60.0
const ORIGIN: Vector3 = Vector3(0.0, 2.0, 0.0)
const SPEED: float = 600.0
const WALL_SIZE: Vector3 = Vector3(8.0, 8.0, 1.0)
const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
const TRACER_SCENE: PackedScene = preload("res://src/weapons/tracer.tscn")

var _rounds: RoundSimulator
var _data: WeaponData
var _landings: Array[Array] = []


func before_each() -> void:
	WorldOrigin.reset()
	_data = WeaponFixtures.steady()
	_data.muzzle_velocity = SPEED
	_data.drag = 0.0
	_data.gravity = 0.0
	_data.max_range = 300.0
	_rounds = RoundSimulator.new()
	add_child_autofree(_rounds)
	_rounds.set_physics_process(false)
	_rounds.round_landed.connect(_on_round_landed)
	_landings.clear()


func after_each() -> void:
	WorldOrigin.reset()


func _on_round_landed(shot: Shot, hit: HitscanResult, velocity: Vector3, owned: bool) -> void:
	_landings.append([shot, hit, velocity, owned])


func _shot(direction: Vector3 = Vector3.FORWARD) -> Shot:
	return Shot.create(WorldOrigin.to_world(ORIGIN), direction, 0.0, _data, 1)


## A wall whose near face is `distance` metres down range.
func _add_wall(distance: float) -> StaticBody3D:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = WALL_SIZE
	shape.shape = box
	wall.add_child(shape)
	wall.collision_layer = PhysicsLayers.WORLD
	wall.set_meta(SurfaceMaterial.META_KEY, STONE)
	wall.position = ORIGIN + Vector3.FORWARD * (distance + WALL_SIZE.z / 2.0)
	add_child_autofree(wall)
	await wait_physics_frames(2)
	return wall


## Steps the simulator until something lands, and returns how many steps
## that took: 0 when it landed on launch.
func _steps_until_landing(limit: int = 120) -> int:
	var steps: int = 0
	while _landings.is_empty() and steps < limit:
		_rounds._physics_process(DELTA)
		steps += 1
	return steps


func test_a_round_within_one_steps_travel_lands_as_it_is_launched() -> void:
	var wall: StaticBody3D = await _add_wall(SPEED * DELTA * 0.8)
	_rounds.launch(_shot())
	assert_eq(_landings.size(), 1)
	assert_eq(_landings[0][1].collider, wall)
	assert_eq(_rounds.get_round_count(), 0)


func test_nothing_lands_sooner_than_the_round_can_fly_there() -> void:
	# 100 m at 600 m/s is ten steps of flight. The round is given its first
	# step on launch, so it arrives on the ninth step after that.
	await _add_wall(99.0)
	_rounds.launch(_shot())
	assert_eq(_landings.size(), 0)
	assert_eq(_steps_until_landing(), 9)
	var hit: HitscanResult = _landings[0][1]
	assert_almost_eq(hit.end_position, ORIGIN + Vector3.FORWARD * 99.0, Vector3.ONE * 0.01)
	assert_almost_eq(_landings[0][2], Vector3.FORWARD * SPEED, Vector3.ONE * 0.01)


func test_a_round_falls_on_its_way_to_the_target() -> void:
	_data.gravity = 9.81
	await _add_wall(150.0)
	_rounds.launch(_shot())
	_steps_until_landing()
	var hit: HitscanResult = _landings[0][1]
	var flight: float = 150.0 / SPEED
	assert_almost_eq(ORIGIN.y - hit.end_position.y, 0.5 * 9.81 * flight * flight, 0.01)
	assert_lt(_landings[0][2].y, -2.0, "and it is still falling when it lands")


func test_a_round_that_strikes_nothing_is_dropped_at_the_end_of_its_range() -> void:
	_rounds.launch(_shot())
	assert_eq(_rounds.get_round_count(), 1)
	_steps_until_landing(40)
	assert_eq(_landings.size(), 0)
	assert_eq(_rounds.get_round_count(), 0)


func test_whose_round_it_is_comes_back_with_the_landing() -> void:
	await _add_wall(5.0)
	_rounds.launch(_shot(), [], true)
	_rounds.launch(_shot(), [], false)
	assert_true(_landings[0][3])
	assert_false(_landings[1][3])


func test_rounds_pass_through_what_they_are_told_to_ignore() -> void:
	var wall: StaticBody3D = await _add_wall(5.0)
	_rounds.launch(_shot(), [wall.get_rid()])
	_steps_until_landing(40)
	assert_eq(_landings.size(), 0)


func test_a_rounds_origin_is_a_world_position_wherever_the_local_origin_is() -> void:
	var wall: StaticBody3D = await _add_wall(50.0)
	var shot: Shot = _shot()
	# The local origin moves 2048 m: the wall moves with the scene, and the
	# round, described in world terms, must still find it.
	WorldOrigin.offset = Vector3i(2048, 0, 0)
	wall.position -= Vector3(2048.0, 0.0, 0.0)
	await wait_physics_frames(2)
	_rounds.launch(shot)
	_steps_until_landing()
	assert_eq(_landings.size(), 1)
	assert_almost_eq(_landings[0][1].end_position.x, -2048.0, 0.01)


func test_the_same_shot_lands_in_the_same_place_at_any_step_rate() -> void:
	_data.gravity = 9.81
	_data.drag = 0.0015
	await _add_wall(120.0)
	var direction: Vector3 = Vector3(0.01, 0.004, -1.0).normalized()
	_rounds.launch(_shot(direction))
	_steps_until_landing()
	var at_sixty: Vector3 = _landings[0][1].end_position
	_landings.clear()
	# A peer whose simulator runs in uneven, smaller steps.
	_rounds.launch(_shot(direction))
	var steps: int = 0
	while _landings.is_empty() and steps < 2000:
		_rounds._physics_process(0.0031 if steps % 2 == 0 else 0.0074)
		steps += 1
	assert_almost_eq(_landings[0][1].end_position, at_sixty, Vector3.ONE * 0.002)


func test_a_tracer_starts_at_the_muzzle_and_joins_the_rounds_path() -> void:
	var tracer: Tracer = TRACER_SCENE.instantiate()
	add_child_autofree(tracer)
	var muzzle_offset: Vector3 = Vector3(0.15, -0.12, -0.5)
	tracer.start(ORIGIN + muzzle_offset)
	_rounds.launch(_shot(), [], true, tracer, muzzle_offset)
	await wait_physics_frames(2)
	await wait_process_frames(1)
	var first: Vector3 = tracer.get_head() - (ORIGIN + Vector3.FORWARD * SPEED * DELTA)
	assert_almost_eq(first.x, muzzle_offset.x * (1.0 - smoothstep(0.0, 12.0, 10.0)), 0.001)
	for _step: int in 3:
		_rounds._physics_process(DELTA)
	await wait_physics_frames(2)
	await wait_process_frames(1)
	var later: Vector3 = tracer.get_head()
	assert_almost_eq(later, ORIGIN + Vector3.FORWARD * SPEED * DELTA * 4.0, Vector3.ONE * 0.001)


func test_clear_drops_rounds_in_flight_with_their_tracers() -> void:
	var tracer: Tracer = TRACER_SCENE.instantiate()
	add_child(tracer)
	_rounds.launch(_shot(), [], true, tracer)
	_rounds.clear()
	assert_eq(_rounds.get_round_count(), 0)
	await wait_process_frames(2)
	assert_false(is_instance_valid(tracer))
