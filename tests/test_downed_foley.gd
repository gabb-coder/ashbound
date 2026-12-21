extends GutTest
## The sounds of a body on the ground, on the real player scene on a stone
## floor, put down by Combat's own PlayerHealth judging as the host
## (offline): the fall is heard as the body meets the ground, not as the
## blow lands nor while it is still in the air, a downed body that lands is
## heard falling, not stepping, and a downed body dragging itself along is
## heard dragging, never stepping.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
const FOLEY: FoleySettings = preload("res://src/player/default_foley_settings.tres")
const FALL_SOUND: SoundSet = preload("res://src/audio/sets/player_downed.tres")
const LOCAL: int = NetManager.HOST_PEER_ID
const SETTLE_FRAMES: int = 70
const TICKS_PER_SECOND: int = 60
## How far above its settled height the eye may be when the fall is heard, m.
const GROUND_SLACK: float = 0.1
## Height of a ledge the player is put down over, m.
const LEDGE_HEIGHT: float = 3.0
## Physics ticks the jump is held, and for a body to come down and settle.
const JUMP_TICKS: int = 2
const COME_DOWN_TICKS: int = 120

var _player: Player
## Every noise made: [sound, eye height above the feet when it was made,
## maker, whether the body was on the ground].
var _heard: Array[Array] = []


func before_each() -> void:
	WorldOrigin.reset()
	Combat.player_health._reset_entries()
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0.0, -0.5, 0.0)
	body.set_meta(SurfaceMaterial.META_KEY, STONE)
	add_child_autofree(body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	await wait_physics_frames(SETTLE_FRAMES)
	_heard.clear()
	EventBus.noise_made.connect(_on_noise_made)


func after_each() -> void:
	EventBus.noise_made.disconnect(_on_noise_made)
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	Combat.player_health._reset_entries()
	GameState.clear_player_position(LOCAL)
	WorldOrigin.reset()


func _on_noise_made(sound: SoundSet, _at: Vector3, _loudness: float, maker: int) -> void:
	var eye: float = _player.get_eye_position().y - _player.global_position.y
	_heard.append([sound, eye, maker, _player.is_grounded()])


func _heard_of(sound: SoundSet) -> Array[Array]:
	return _heard.filter(func(noise: Array) -> bool: return noise[0] == sound)


func _put_down() -> void:
	var ahead: Vector3 = _player.get_world_position() + Vector3(0.0, 1.5, -5.0)
	assert_true(Combat.player_health.damage(LOCAL, 200.0, ahead, &"test"))


func test_the_fall_is_heard_as_the_body_meets_the_ground() -> void:
	var settings: PlayerMovementSettings = _player.movement_settings
	_put_down()
	assert_eq(_heard_of(FALL_SOUND).size(), 0, "not as the blow lands")
	await wait_physics_frames(roundi(settings.downed_seconds * TICKS_PER_SECOND) + 10)
	var falls: Array[Array] = _heard_of(FALL_SOUND)
	assert_eq(falls.size(), 1, "once")
	if falls.size() == 1:
		assert_lt(falls[0][1] as float, settings.downed_eye_height + GROUND_SLACK, "on the ground")
		assert_eq(falls[0][2], LOCAL, "made by the body that fell")
	await wait_physics_frames(TICKS_PER_SECOND)
	assert_eq(_heard_of(FALL_SOUND).size(), 1, "and not again while it lies there")


func test_a_downed_body_drags_itself_along_without_a_footfall() -> void:
	_put_down()
	await wait_physics_frames(TICKS_PER_SECOND)
	_heard.clear()
	var steps_before: int = _player.get_movement_state().step_count
	Input.action_press(&"move_forward")
	await wait_physics_frames(TICKS_PER_SECOND * 4)
	assert_gt(_player.get_movement_state().step_count, steps_before, "it crawled")
	assert_eq(_heard_of(STONE.footstep_sound).size(), 0, "no footfalls")
	var crawl: SoundSet = FOLEY.get(&"crawl")
	assert_not_null(crawl, "the foley has a sound for it")
	if crawl != null:
		assert_gt(_heard_of(crawl).size(), 0, "heard dragging itself")


func test_a_body_put_down_over_a_ledge_is_heard_falling_once_it_lands() -> void:
	_player.global_position = Vector3.UP * LEDGE_HEIGHT
	_put_down()
	await wait_physics_frames(COME_DOWN_TICKS)
	_assert_one_fall_on_the_ground()


func test_a_body_put_down_mid_jump_is_heard_falling_once_it_lands() -> void:
	Input.action_press(&"jump")
	await wait_physics_frames(JUMP_TICKS)
	Input.action_release(&"jump")
	assert_false(_player.is_grounded(), "in the air when hit")
	_heard.clear()
	_put_down()
	await wait_physics_frames(COME_DOWN_TICKS)
	_assert_one_fall_on_the_ground()


## The fall was heard once, on the ground, and the landing was that fall: no
## footfall or landing of feet.
func _assert_one_fall_on_the_ground() -> void:
	var falls: Array[Array] = _heard_of(FALL_SOUND)
	assert_eq(falls.size(), 1, "one fall")
	if falls.size() == 1:
		assert_true(falls[0][3], "heard once on the ground")
	assert_eq(_heard_of(STONE.footstep_sound).size(), 0, "no footfall")
	assert_eq(_heard_of(FOLEY.land).size(), 0, "no landing on its feet")
