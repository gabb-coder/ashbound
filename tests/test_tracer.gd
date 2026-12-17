extends GutTest

const TRACER_SCENE: PackedScene = preload("res://src/weapons/tracer.tscn")
const MUZZLE: Vector3 = Vector3(1.0, 2.0, 3.0)
const SPEED: float = 800.0
const TOLERANCE: Vector3 = Vector3.ONE * 0.0001

var _tracer: Tracer


func before_each() -> void:
	_tracer = TRACER_SCENE.instantiate()
	add_child(_tracer)
	_tracer.start(MUZZLE)


func after_each() -> void:
	if is_instance_valid(_tracer):
		_tracer.free()


## Lets the frames the move is drawn across go by, then draws once more.
func _settle() -> void:
	await wait_physics_frames(2)
	await wait_process_frames(2)


func test_nothing_is_drawn_until_the_round_has_moved() -> void:
	await wait_process_frames(2)
	assert_false(_tracer.visible)


func test_streak_trails_behind_the_round_along_its_path() -> void:
	var head: Vector3 = MUZZLE + Vector3.FORWARD * 40.0
	_tracer.fly_to(head, SPEED)
	await _settle()
	assert_true(_tracer.visible)
	assert_almost_eq(_tracer.get_head(), head, TOLERANCE)
	var length: float = SPEED * _tracer.streak_seconds
	assert_almost_eq(_tracer.get_length(), length, 0.0001)
	assert_almost_eq(_tracer.global_position, head + Vector3.BACK * length / 2.0, TOLERANCE)
	assert_almost_eq(-_tracer.global_basis.z, Vector3.FORWARD, TOLERANCE)
	assert_almost_eq(_tracer.get_node("Mesh").scale.z, length, 0.0001)


func test_streak_is_its_real_width_up_close() -> void:
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.global_position = MUZZLE
	camera.make_current()
	_tracer.fly_to(MUZZLE + Vector3.FORWARD * 4.0, SPEED)
	await _settle()
	assert_almost_eq(_tracer.get_width(), _tracer.thickness, 0.0001)


func test_far_streak_is_widened_to_stay_visible() -> void:
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.global_position = MUZZLE
	camera.make_current()
	_tracer.fly_to(MUZZLE + Vector3.FORWARD * 200.0, SPEED)
	await _settle()
	var wanted: float = 200.0 * _tracer.glare_milliradians * 0.001
	assert_almost_eq(_tracer.get_width(), wanted, 0.001)
	assert_almost_eq(_tracer.get_node("Mesh").scale.x, wanted, 0.001)


func test_streak_never_reaches_back_past_the_muzzle() -> void:
	_tracer.fly_to(MUZZLE + Vector3.FORWARD * 2.0, SPEED)
	await _settle()
	assert_almost_eq(_tracer.get_length(), 2.0, 0.0001)


func test_round_is_drawn_between_the_steps_it_moves_on() -> void:
	_tracer.fly_to(MUZZLE + Vector3.FORWARD * 10.0, SPEED)
	var between: float = (_tracer.get_head() - MUZZLE).length()
	assert_between(between, 0.0, 10.0)
	await _settle()
	assert_almost_eq((_tracer.get_head() - MUZZLE).length(), 10.0, 0.0001)


func test_points_along_a_slanted_path() -> void:
	var along: Vector3 = Vector3(3.0, 4.0, -12.0)
	_tracer.fly_to(MUZZLE + along, SPEED)
	await _settle()
	assert_almost_eq(-_tracer.global_basis.z, along.normalized(), TOLERANCE)


func test_handles_a_shot_straight_up() -> void:
	_tracer.fly_to(MUZZLE + Vector3.UP * 30.0, SPEED)
	await _settle()
	assert_true(_tracer.global_transform.is_finite())
	assert_almost_eq(-_tracer.global_basis.z, Vector3.UP, TOLERANCE)


func test_a_streak_too_short_to_see_is_not_drawn() -> void:
	_tracer.fly_to(MUZZLE + Vector3.FORWARD * (_tracer.minimum_length / 2.0), SPEED)
	await _settle()
	assert_false(_tracer.visible)


func test_keeps_flying_until_it_is_told_the_round_stopped() -> void:
	_tracer.fly_to(MUZZLE + Vector3.FORWARD * 40.0, SPEED)
	await wait_seconds(_tracer.fade_seconds + 0.3)
	assert_true(is_instance_valid(_tracer))
	assert_false(_tracer.is_finished())


func test_burns_out_where_the_round_stopped_and_removes_itself() -> void:
	_tracer.fly_to(MUZZLE + Vector3.FORWARD * 40.0, SPEED)
	_tracer.finish(MUZZLE + Vector3.FORWARD * 55.0, SPEED)
	assert_true(_tracer.is_finished())
	await wait_seconds(_tracer.fade_seconds + 0.3)
	assert_false(is_instance_valid(_tracer))


func test_stays_with_the_world_through_an_origin_shift() -> void:
	var head: Vector3 = MUZZLE + Vector3.FORWARD * 40.0
	_tracer.fly_to(head, SPEED)
	await _settle()
	var shift: Vector3 = Vector3(512.0, 0.0, -256.0)
	EventBus.world_origin_shifted.emit(shift)
	await wait_process_frames(2)
	assert_almost_eq(_tracer.get_head(), head - shift, TOLERANCE)
