extends GutTest

const TRACER_SCENE: PackedScene = preload("res://src/weapons/tracer.tscn")
const FROM: Vector3 = Vector3(1.0, 2.0, 3.0)
const TOLERANCE: Vector3 = Vector3.ONE * 0.0001

var _tracer: Tracer


func before_each() -> void:
	_tracer = TRACER_SCENE.instantiate()
	add_child(_tracer)


func after_each() -> void:
	if is_instance_valid(_tracer):
		_tracer.free()


func test_lies_between_the_two_points() -> void:
	var to: Vector3 = FROM + Vector3(0.0, 0.0, -10.0)
	_tracer.stretch(FROM, to)
	assert_true(_tracer.visible)
	assert_almost_eq(_tracer.get_length(), 10.0, 0.0001)
	assert_almost_eq(_tracer.global_position, (FROM + to) / 2.0, TOLERANCE)
	assert_almost_eq(-_tracer.global_basis.z, Vector3.FORWARD, TOLERANCE)
	assert_almost_eq(_tracer.get_node("Mesh").scale.z, 10.0, 0.0001)


func test_points_along_a_slanted_path() -> void:
	var along: Vector3 = Vector3(3.0, 4.0, -12.0)
	_tracer.stretch(FROM, FROM + along)
	assert_almost_eq(_tracer.get_length(), 13.0, 0.0001)
	assert_almost_eq(-_tracer.global_basis.z, along.normalized(), TOLERANCE)


func test_handles_a_shot_straight_up() -> void:
	_tracer.stretch(FROM, FROM + Vector3.UP * 5.0)
	assert_true(_tracer.global_transform.is_finite())
	assert_almost_eq(-_tracer.global_basis.z, Vector3.UP, TOLERANCE)


func test_a_path_too_short_to_see_is_not_drawn() -> void:
	_tracer.stretch(FROM, FROM + Vector3.FORWARD * (_tracer.minimum_length / 2.0))
	assert_false(_tracer.visible)


func test_removes_itself() -> void:
	await wait_seconds(_tracer.lifetime_seconds + 0.2)
	assert_false(is_instance_valid(_tracer))
