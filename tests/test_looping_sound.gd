extends GutTest
## A lasting sound is dulled by what stands between it and the listener.

const SOURCE: Vector3 = Vector3(0.0, 1.0, -10.0)
const LEVEL_DB: float = -20.0
const SETTLE_SECONDS: float = 1.5

var _sound: LoopingSound
var _camera: Camera3D
var _propagation: SoundPropagation


func before_each() -> void:
	_propagation = SoundPropagation.new()
	_camera = Camera3D.new()
	add_child_autofree(_camera)
	_camera.global_position = Vector3(0.0, 1.0, 0.0)
	_camera.make_current()
	var stream: AudioStreamWAV = SoundFixtures.recording(1.0)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = stream.data.size() / 2
	_sound = LoopingSound.new()
	_sound.stream = stream
	_sound.propagation = _propagation
	_sound.level_db = LEVEL_DB
	add_child_autofree(_sound)
	_sound.global_position = SOURCE


func test_it_does_not_run_until_started_and_stops_when_told() -> void:
	assert_false(_sound.playing)
	_sound.set_running(true)
	assert_true(_sound.playing)
	_sound.set_running(false)
	assert_false(_sound.playing)


func test_in_the_open_it_plays_at_its_level_on_the_world_bus() -> void:
	_sound.set_running(true)
	await wait_seconds(0.3)
	assert_almost_eq(_sound.get_blocked(), 0.0, 0.001)
	assert_almost_eq(_sound.volume_db, LEVEL_DB, 0.01)
	assert_eq(_sound.bus, SoundPool.BUS_WORLD)


func test_a_wall_in_the_way_lowers_and_muffles_it_and_it_comes_back() -> void:
	_sound.set_running(true)
	var wall: StaticBody3D = SoundFixtures.wall(-5.0)
	add_child_autofree(wall)
	await wait_seconds(SETTLE_SECONDS)
	assert_almost_eq(_sound.get_blocked(), 1.0, 0.001)
	assert_almost_eq(_sound.volume_db, LEVEL_DB + _propagation.blocked_db, 0.1)
	assert_eq(_sound.bus, SoundPool.BUS_MUFFLED)
	wall.position.y = 100.0
	await wait_seconds(SETTLE_SECONDS)
	assert_almost_eq(_sound.volume_db, LEVEL_DB, 0.1, "clear again")
	assert_eq(_sound.bus, SoundPool.BUS_WORLD)


func test_what_is_in_the_way_does_not_matter_out_of_earshot() -> void:
	_sound.max_distance = 8.0
	_sound.set_running(true)
	add_child_autofree(SoundFixtures.wall(-5.0))
	await wait_seconds(0.3)
	assert_eq(_sound.get_blocked(), 0.0, "10 m off, heard to 8: no ray is cast")
	_sound.max_distance = 12.0
	await wait_seconds(0.3)
	assert_almost_eq(_sound.get_blocked(), 1.0, 0.001, "in earshot again")


func test_its_level_eases_rather_than_jumps() -> void:
	_sound.set_running(true)
	add_child_autofree(SoundFixtures.wall(-5.0))
	await wait_physics_frames(3)
	assert_lt(_sound.volume_db, LEVEL_DB, "on its way down")
	assert_gt(_sound.volume_db, LEVEL_DB + _propagation.blocked_db + 1.0, "but not there yet")
