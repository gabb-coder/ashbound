extends HealthCase
## What the local player is shown of a blow, on the real player scene: the
## camera flinches without turning its view off the line shots go, and the
## flinch, the camera kick and the damage arc all take how hard a hit lands
## from the one scale in the health settings.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const FLOOR_SIZE: Vector3 = Vector3(40.0, 1.0, 40.0)
const SETTLE_TICKS: int = 10
## Frames watched after a blow; the kick peaks within a tenth of a second.
const WATCHED_FRAMES: int = 20
## Frames for a kick to die away before the next.
const SETTLED_FRAMES: int = 90
## Where the blow comes from, from the player's feet: straight ahead.
const AHEAD: Vector3 = Vector3(0.0, 1.5, -5.0)
## A full-strength hit on a scale twice the default one, and half of it, hp.
const DOUBLED_FULL_DAMAGE: float = 80.0
const HALF_OF_DOUBLED: float = 40.0
## Angle between two views below which they look the same way, radians.
const SAME_WAY: float = 1e-4
## A canonical origin far enough out that a blow taken in the wrong space
## would come from the side, m.
const FAR_ORIGIN: Vector3i = Vector3i(600, 0, 0)
## Least lift of the view a full blow from ahead gives, m (the most is
## CameraRigSettings.hurt_max_lift), and the most sideways push or roll it
## may give, m and radians.
const LEAST_LIFT: float = 0.02
const MOST_SIDEWAYS: float = 0.005
## A heavy hit and a light one landed during its flinch, hp.
const HEAVY_HIT: float = 40.0
const LIGHT_HIT: float = 4.0

var _player: Player
var _camera: Camera3D
var _rig: CameraRig


func before_each() -> void:
	super()
	WorldOrigin.reset()
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = FLOOR_SIZE
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0.0, -FLOOR_SIZE.y / 2.0, 0.0)
	add_child_autofree(body)
	_player = PLAYER_SCENE.instantiate()
	_player.set_multiplayer_authority(LOCAL)
	add_child_autofree(_player)
	_rig = _player.get_node("Head")
	_camera = _player.get_node("Head/Camera3D")
	for _tick: int in SETTLE_TICKS:
		await get_tree().physics_frame


func after_each() -> void:
	super()
	WorldOrigin.reset()


## Raises a blow of `amount` hp on the local player and returns the furthest
## the camera was pushed, m, and the widest it turned from where shots go,
## radians, over the frames after it.
func _blow(amount: float) -> Vector2:
	var source: Vector3 = _player.get_world_position() + AHEAD
	EventBus.player_hurt.emit(LOCAL, amount, source, &"test")
	var pushed: float = 0.0
	var turned: float = 0.0
	for _frame: int in WATCHED_FRAMES:
		await wait_process_frames(1)
		pushed = maxf(pushed, _camera.position.length())
		turned = maxf(turned, _camera.global_basis.z.angle_to(_rig.global_basis.z))
	return Vector2(pushed, turned)


## Raises a full blow from `ahead` of the player's facing and returns the
## most the camera was lifted (m), pushed sideways (m) and rolled (radians)
## over the frames after it.
func _peaks_of_a_blow_from(ahead: Vector3) -> Vector3:
	var source: Vector3 = _player.get_world_position() + _player.global_basis * ahead
	EventBus.player_hurt.emit(LOCAL, health.settings.hurt_full_damage, source, &"test")
	var peaks: Vector3 = Vector3.ZERO
	for _frame: int in WATCHED_FRAMES:
		await wait_process_frames(1)
		peaks.x = maxf(peaks.x, _camera.position.y)
		peaks.y = maxf(peaks.y, absf(_camera.position.x))
		peaks.z = maxf(peaks.z, absf(_camera.rotation.z))
	return peaks


func _assert_kicked_as_from_ahead(peaks: Vector3, case: String) -> void:
	assert_gt(peaks.x, LEAST_LIFT, "%s: a blow from ahead lifts the view" % case)
	assert_lt(peaks.y, MOST_SIDEWAYS, "%s: and does not push it sideways" % case)
	assert_lt(peaks.z, MOST_SIDEWAYS, "%s: or roll it" % case)


func test_a_blow_from_ahead_lifts_the_view_whichever_way_the_player_faces() -> void:
	_player.rotation.y = PI / 2.0
	await wait_physics_frames(2)
	_assert_kicked_as_from_ahead(await _peaks_of_a_blow_from(AHEAD), "turned a quarter")


func test_a_blow_from_ahead_lifts_the_view_after_the_origin_has_moved() -> void:
	WorldOrigin.offset = FAR_ORIGIN
	await wait_physics_frames(2)
	_assert_kicked_as_from_ahead(await _peaks_of_a_blow_from(AHEAD), "origin 600 m out")


func test_a_light_hit_during_a_heavy_flinch_keeps_the_heavier_slow() -> void:
	EventBus.player_hurt.emit(LOCAL, HEAVY_HIT, _player.get_world_position() + AHEAD, &"test")
	var heavy: float = _player._locomotion.speed_scale
	assert_lt(heavy, 1.0, "the heavy hit slows the player")
	EventBus.player_hurt.emit(LOCAL, LIGHT_HIT, _player.get_world_position() + AHEAD, &"test")
	assert_almost_eq(_player._locomotion.speed_scale, heavy, 1e-6, "the light hit does not lift it")


func test_a_blow_never_turns_the_view_off_the_line_shots_go() -> void:
	var seen: Vector2 = await _blow(health.settings.hurt_full_damage)
	assert_gt(seen.x, 0.005, "the camera is knocked back")
	assert_lt(seen.y, SAME_WAY, "the crosshair stays where rounds go")


func test_the_camera_kick_and_the_damage_arc_take_the_health_settings_scale() -> void:
	health.settings.hurt_full_damage = DOUBLED_FULL_DAMAGE
	var arcs: HudDamageDirection = HudDamageDirection.new()
	arcs.min_strength = 0.0
	add_child_autofree(arcs)
	arcs.set_process(false)
	var half: Vector2 = await _blow(HALF_OF_DOUBLED)
	assert_almost_eq(_player._locomotion.speed_scale, 0.75, 1e-6, "half the full flinch")
	assert_almost_eq(arcs.get_arc_alpha(0), 0.5, 1e-6, "a half-strength arc")
	await wait_process_frames(SETTLED_FRAMES)
	var full: Vector2 = await _blow(DOUBLED_FULL_DAMAGE)
	assert_almost_eq(arcs.get_arc_alpha(1), 1.0, 1e-6)
	assert_almost_eq(half.x, full.x * 0.5, full.x * 0.1, "a half-strength camera kick")
