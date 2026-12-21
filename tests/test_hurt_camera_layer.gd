extends GutTest
## The camera's flinch from a blow: on its own, and on the real player's
## camera, where it moves the Camera3D only and never turns its view.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const FLOOR_SIZE: Vector3 = Vector3(40.0, 1.0, 40.0)
const SETTLE_FRAMES: int = 10
## From the blow toward the eye, in camera space: a blow from straight ahead
## comes back toward the camera (+Z).
const FROM_AHEAD: Vector3 = Vector3.BACK
const FROM_BEHIND: Vector3 = Vector3.FORWARD
const FROM_RIGHT: Vector3 = Vector3.LEFT
## Two rates with common moments every 1/6 s, where both are sampled.
const SLOW_HZ: int = 30
const FAST_HZ: int = 144
const COMMON_STEP_SECONDS: float = 1.0 / 6.0
const SETTLE_SECONDS: float = 1.0

var _settings: CameraRigSettings


func before_each() -> void:
	_settings = CameraRigSettings.new()


## Lift at every common moment over SETTLE_SECONDS, stepping at `rate` Hz.
func _lift_track(rate: int, strength: float) -> Array[float]:
	var layer: HurtCameraLayer = HurtCameraLayer.new()
	layer.kick(strength, FROM_AHEAD, _settings)
	var per_common: int = roundi(rate * COMMON_STEP_SECONDS)
	var track: Array[float] = []
	for _moment: int in roundi(SETTLE_SECONDS / COMMON_STEP_SECONDS):
		for _step: int in per_common:
			layer.step(1.0 / rate, _settings)
		track.append(layer.offset.y)
	return track


## Largest lift reached after a kick of `strength` from ahead.
func _peak_lift(strength: float) -> float:
	var layer: HurtCameraLayer = HurtCameraLayer.new()
	layer.kick(strength, FROM_AHEAD, _settings)
	var peak: float = 0.0
	for _step: int in FAST_HZ:
		layer.step(1.0 / FAST_HZ, _settings)
		peak = maxf(peak, layer.offset.y)
	return peak


func test_settles_the_same_at_30_and_144_hz() -> void:
	var slow: Array[float] = _lift_track(SLOW_HZ, 1.0)
	var fast: Array[float] = _lift_track(FAST_HZ, 1.0)
	assert_gt(slow[0], 0.005, "still lifted a sixth of a second in")
	for index: int in slow.size():
		assert_almost_eq(slow[index], fast[index], 1e-6, "same lift at the same moment")
	assert_almost_eq(fast[-1], 0.0, 0.0002, "settled within a second")


func test_lift_grows_with_strength_and_stops_growing_at_full_strength() -> void:
	var quarter: float = _peak_lift(0.25)
	var half: float = _peak_lift(0.5)
	assert_almost_eq(half, quarter * 2.0, 1e-6, "in proportion to how hard it lands")
	var at_full: float = _peak_lift(1.0)
	assert_almost_eq(at_full, _settings.hurt_max_lift, 0.0005, "a full blow lifts it the most")
	assert_almost_eq(_peak_lift(2.0), at_full, 1e-6, "no harder past full strength")
	assert_eq(_peak_lift(0.0), 0.0, "no strength, no flinch")


func test_the_head_is_knocked_away_from_the_blow() -> void:
	var ahead: HurtCameraLayer = HurtCameraLayer.new()
	var behind: HurtCameraLayer = HurtCameraLayer.new()
	var right: HurtCameraLayer = HurtCameraLayer.new()
	ahead.kick(1.0, FROM_AHEAD, _settings)
	behind.kick(1.0, FROM_BEHIND, _settings)
	right.kick(1.0, FROM_RIGHT, _settings)
	var quick: float = 1.0 / _settings.hurt_frequency
	for layer: HurtCameraLayer in [ahead, behind, right]:
		layer.step(quick, _settings)
	assert_gt(ahead.offset.y, 0.0, "a blow from ahead lifts the view")
	assert_gt(ahead.offset.z, 0.0, "and pushes the camera back")
	assert_lt(behind.offset.y, 0.0, "one from behind drops it")
	assert_gt(right.roll, 0.0, "one from the right tilts the head left")
	assert_lt(right.offset.x, 0.0, "and pushes it left")
	assert_almost_eq(right.offset.y, 0.0, 1e-9)
	assert_lt(right.offset.length(), _settings.hurt_max_offset + 1e-6, "a small push")


func test_on_the_player_it_moves_the_camera_only_and_camera_motion_zero_stills_it() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = FLOOR_SIZE
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0.0, -FLOOR_SIZE.y / 2.0, 0.0)
	add_child_autofree(floor_body)
	var player: Player = PLAYER_SCENE.instantiate()
	add_child_autofree(player)
	var rig: CameraRig = player.get_node("Head")
	var camera: Camera3D = player.get_node("Head/Camera3D")
	rig.settings = rig.settings.duplicate()
	await wait_physics_frames(SETTLE_FRAMES)

	var aim: Basis = rig.global_basis
	rig.add_hurt(1.0, FROM_AHEAD)
	var most_lift: float = 0.0
	var most_turn: float = 0.0
	for _frame: int in 10:
		await wait_process_frames(1)
		most_lift = maxf(most_lift, camera.position.y)
		most_turn = maxf(most_turn, camera.global_basis.z.angle_to(rig.global_basis.z))
	assert_gt(most_lift, 0.01, "the camera flinches")
	assert_lt(most_turn, 1e-4, "without turning the view")
	assert_true(rig.global_basis.is_equal_approx(aim), "where shots go does not move")

	rig.settings.camera_motion = 0.0
	rig.add_hurt(1.0, FROM_RIGHT)
	var largest: float = 0.0
	for _frame: int in 10:
		await wait_process_frames(1)
		largest = maxf(largest, absf(camera.rotation.x) + absf(camera.rotation.z))
		largest = maxf(largest, camera.position.length())
	assert_eq(largest, 0.0, "camera motion 0 removes the flinch")


func test_a_blow_with_no_direction_kicks_as_one_from_straight_ahead() -> void:
	var unknown: HurtCameraLayer = HurtCameraLayer.new()
	var ahead: HurtCameraLayer = HurtCameraLayer.new()
	unknown.kick(1.0, Vector3.ZERO, _settings)
	ahead.kick(1.0, FROM_AHEAD, _settings)
	for _step: int in 6:
		unknown.step(1.0 / FAST_HZ, _settings)
		ahead.step(1.0 / FAST_HZ, _settings)
	assert_gt(unknown.offset.y, 0.0, "kicked")
	assert_eq(unknown.offset, ahead.offset)
	assert_eq(unknown.roll, ahead.roll)
