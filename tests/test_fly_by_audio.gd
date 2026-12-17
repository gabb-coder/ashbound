extends GutTest

const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
const LISTENER: Vector3 = Vector3(0.0, 1.6, 0.0)
## A round flying along -Z this far to the listener's right.
const MISS_BY: float = 2.0

var _fly_by: FlyByAudio
var _camera: Camera3D


func before_each() -> void:
	WorldOrigin.reset()
	_fly_by = FlyByAudio.new()
	add_child_autofree(_fly_by)
	_camera = Camera3D.new()
	add_child_autofree(_camera)
	_camera.global_position = LISTENER
	_camera.make_current()
	watch_signals(EventBus)


func after_each() -> void:
	Combat.rounds.clear()


## Flies a level round along -Z from 20 m ahead of the listener, passing
## `beside` metres to their right.
func _fly_past(beside: float, owned: bool = false) -> void:
	var data: WeaponData = RIFLE.duplicate()
	data.zero_range = 0.0
	data.gravity = 0.0
	var origin: Vector3 = LISTENER + Vector3(beside, 0.0, -20.0)
	Combat.rounds.launch(Shot.create(origin, Vector3.BACK, 0.0, data, 7), [], owned)
	await wait_physics_frames(6)


func test_the_nearest_point_counts_only_on_the_piece_that_passes_it() -> void:
	var point: Vector3 = Vector3(0.0, 0.0, 0.0)
	var beside: Vector3 = Vector3(2.0, 0.0, 0.0)
	assert_almost_eq(
		FlyByAudio.nearest_point_passed(Vector3(2.0, 0.0, -5.0), Vector3(2.0, 0.0, 5.0), point),
		beside,
		Vector3.ONE * 0.0001,
	)
	assert_eq(
		FlyByAudio.nearest_point_passed(Vector3(2.0, 0.0, -9.0), Vector3(2.0, 0.0, -1.0), point),
		Vector3.INF,
		"still coming",
	)
	assert_eq(
		FlyByAudio.nearest_point_passed(Vector3(2.0, 0.0, 1.0), Vector3(2.0, 0.0, 9.0), point),
		Vector3.INF,
		"already gone",
	)
	assert_eq(FlyByAudio.nearest_point_passed(beside, beside, point), Vector3.INF, "not moving")


func test_a_round_passing_close_cracks_once_from_where_it_came_nearest() -> void:
	await _fly_past(MISS_BY)
	assert_signal_emit_count(EventBus, "noise_made", 1)
	var heard: Array = get_signal_parameters(EventBus, "noise_made")
	assert_eq(heard[0], RIFLE.sounds.fly_by)
	assert_almost_eq(heard[1] as Vector3, LISTENER + Vector3(MISS_BY, 0.0, 0.0), Vector3.ONE * 0.01)
	assert_almost_eq(heard[2] as float, 1.0 - MISS_BY / RIFLE.sounds.fly_by_distance, 0.01)
	assert_eq(heard[3], 0, "nobody's body made it")


func test_the_closer_it_passes_the_louder() -> void:
	await _fly_past(0.5)
	var close: float = get_signal_parameters(EventBus, "noise_made")[2]
	await _fly_past(4.0)
	var wide: float = get_signal_parameters(EventBus, "noise_made")[2]
	assert_gt(close, wide)


func test_a_round_passing_wide_is_not_heard() -> void:
	await _fly_past(RIFLE.sounds.fly_by_distance + 1.0)
	assert_signal_not_emitted(EventBus, "noise_made")


func test_a_peers_own_rounds_are_not_listened_for() -> void:
	await _fly_past(MISS_BY, true)
	assert_signal_not_emitted(EventBus, "noise_made")


func test_a_round_stopped_short_of_the_listener_does_not_pass() -> void:
	var wall: StaticBody3D = SoundFixtures.wall(-10.0)
	add_child_autofree(wall)
	await wait_physics_frames(2)
	await _fly_past(MISS_BY)
	assert_signal_not_emitted(EventBus, "noise_made")
