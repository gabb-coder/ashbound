extends GutTest

const PROPAGATION: SoundPropagation = preload("res://src/audio/default_sound_propagation.tres")
const FAR: Vector3 = Vector3(0.0, 1.0, -68.6)

var _pool: SoundPool
var _camera: Camera3D


func before_each() -> void:
	WorldOrigin.reset()
	_pool = SoundPool.new()
	_pool.propagation = PROPAGATION
	_pool.world_voices = 4
	_pool.body_voices = 3
	add_child_autofree(_pool)


func after_each() -> void:
	WorldOrigin.reset()


func _add_listener(at: Vector3 = Vector3(0.0, 1.6, 0.0)) -> void:
	_camera = Camera3D.new()
	add_child_autofree(_camera)
	_camera.global_position = at
	_camera.make_current()


func _world_voice(index: int = 0) -> AudioStreamPlayer3D:
	return _pool.get_world_voices_playing()[index]


func test_a_sound_in_the_head_plays_one_recording_of_each_layer() -> void:
	var sound: SoundSet = SoundFixtures.sound()
	sound.layers.append(SoundFixtures.layer())
	_pool.play_in_head(sound, 1.0)
	assert_eq(_pool.get_playing_count(), 2)
	assert_eq(_pool.get_playing_count_of(sound), 2)
	assert_eq(_pool.get_world_voices_playing().size(), 0, "nothing out in the world")


func test_a_layer_stays_out_below_its_loudness() -> void:
	var sound: SoundSet = SoundFixtures.sound()
	sound.layers.append(SoundFixtures.layer())
	sound.layers[1].min_loudness = 0.7
	_pool.play_in_head(sound, 0.5)
	assert_eq(_pool.get_playing_count(), 1)
	_pool.play_in_head(sound, 0.7)
	assert_eq(_pool.get_playing_count(), 3)


func test_loudness_and_the_layer_set_the_level() -> void:
	var sound: SoundSet = SoundFixtures.sound()
	sound.quietest_db = -10.0
	sound.layers[0].volume_db = -3.0
	_pool.play_at(sound, Vector3.ZERO, 0.5)
	assert_almost_eq(_world_voice().volume_db, -8.0, 0.0001)


func test_a_world_sound_comes_from_where_it_was_made_and_carries_as_its_layer_says() -> void:
	var sound: SoundSet = SoundFixtures.sound()
	sound.layers[0].full_volume_distance = 7.0
	sound.layers[0].max_distance = 90.0
	WorldOrigin.update_origin(Vector3(600.0, 0.0, 0.0))
	_pool.play_at(sound, Vector3(604.0, 2.0, -3.0), 1.0)
	var voice: AudioStreamPlayer3D = _world_voice()
	assert_almost_eq(voice.global_position, Vector3(4.0, 2.0, -3.0), Vector3.ONE * 0.001)
	assert_almost_eq(voice.unit_size, 7.0, 0.0001)
	assert_almost_eq(voice.max_distance, 90.0, 0.0001)
	assert_eq(voice.bus, SoundPool.BUS_WORLD)
	assert_true(sound.layers[0].streams.has(voice.stream))


func test_a_playing_sound_stays_put_when_the_origin_moves() -> void:
	_pool.play_at(SoundFixtures.sound(), Vector3(10.0, 0.0, 0.0), 1.0)
	WorldOrigin.update_origin(Vector3(600.0, 0.0, 0.0))
	assert_almost_eq(_world_voice().global_position, Vector3(-590.0, 0.0, 0.0), Vector3.ONE * 0.001)


func test_a_distant_sound_is_heard_only_once_it_has_had_time_to_arrive() -> void:
	_add_listener(Vector3(0.0, 1.0, 0.0))
	_pool.play_at(SoundFixtures.sound(), FAR, 1.0)
	assert_eq(_pool.get_playing_count(), 0, "68.6 m is 0.2 s away")
	assert_eq(_pool.get_on_the_way_count(), 1)
	await wait_seconds(0.1)
	assert_eq(_pool.get_playing_count(), 0, "still on its way")
	await wait_seconds(0.2)
	assert_eq(_pool.get_playing_count(), 1)
	assert_eq(_pool.get_on_the_way_count(), 0)
	assert_almost_eq(_world_voice().global_position, FAR, Vector3.ONE * 0.001)


func test_a_near_sound_is_heard_at_once() -> void:
	_add_listener()
	_pool.play_at(SoundFixtures.sound(), Vector3(0.0, 1.0, -3.0), 1.0)
	assert_eq(_pool.get_playing_count(), 1)


func test_a_sound_behind_a_wall_is_quieter_and_muffled() -> void:
	_add_listener()
	add_child_autofree(SoundFixtures.wall(-2.0))
	await wait_physics_frames(2)
	var sound: SoundSet = SoundFixtures.sound()
	_pool.play_at(sound, Vector3(0.0, 1.6, -4.0), 1.0)
	_pool.play_at(sound, Vector3(0.0, 1.6, -1.0), 1.0)
	var behind: AudioStreamPlayer3D = _world_voice(0)
	var in_front: AudioStreamPlayer3D = _world_voice(1)
	assert_eq(behind.bus, SoundPool.BUS_MUFFLED)
	assert_almost_eq(behind.volume_db, PROPAGATION.blocked_db, 0.0001)
	assert_eq(in_front.bus, SoundPool.BUS_WORLD)
	assert_almost_eq(in_front.volume_db, 0.0, 0.0001)


func test_when_every_voice_is_busy_the_oldest_gives_way() -> void:
	var sounds: Array[SoundSet] = []
	for index: int in 5:
		sounds.append(SoundFixtures.sound())
		_pool.play_at(sounds[index], Vector3.ZERO, 1.0)
	assert_eq(_pool.get_playing_count(), 4, "four voices")
	assert_eq(_pool.get_playing_count_of(sounds[0]), 0, "the first was cut short")
	for index: int in range(1, 5):
		assert_eq(_pool.get_playing_count_of(sounds[index]), 1)


func test_a_layer_keeps_to_its_limit_of_voices() -> void:
	var tail: SoundSet = SoundFixtures.sound()
	tail.layers[0].max_voices = 2
	var other: SoundSet = SoundFixtures.sound()
	_pool.play_at(other, Vector3.ZERO, 1.0)
	for shot: int in 3:
		_pool.play_at(tail, Vector3.ZERO, 1.0)
	assert_eq(_pool.get_playing_count_of(tail), 2)
	assert_eq(_pool.get_playing_count_of(other), 1, "it gave way to itself, not to another")


func test_a_voice_is_free_again_once_its_recording_ends() -> void:
	_pool.play_at(SoundFixtures.sound(&"short", 3, 0.05), Vector3.ZERO, 1.0)
	assert_eq(_pool.get_playing_count(), 1)
	await wait_seconds(0.4)
	assert_eq(_pool.get_playing_count(), 0)


func test_a_sound_cut_short_falls_away_and_no_other_does() -> void:
	var sound: SoundSet = SoundFixtures.sound()
	_pool.play_at(sound, Vector3.ZERO, 1.0)
	_pool.play_at(sound, Vector3(1.0, 0.0, 0.0), 1.0)
	_pool.cut(sound, Vector3.ZERO)
	assert_eq(_pool.get_playing_count_of(sound), 2, "not all at once")
	_pool._process(0.05)
	_pool._process(1.0)
	assert_eq(_pool.get_playing_count_of(sound), 1)
	assert_almost_eq(_world_voice().global_position, Vector3(1.0, 0.0, 0.0), Vector3.ONE * 0.001)


func test_a_sound_cut_short_on_its_way_never_arrives() -> void:
	_add_listener()
	var sound: SoundSet = SoundFixtures.sound()
	_pool.play_at(sound, FAR, 1.0)
	assert_eq(_pool.get_on_the_way_count(), 1)
	_pool.cut(sound, FAR)
	assert_eq(_pool.get_on_the_way_count(), 0)


func test_a_sound_made_too_far_off_to_hear_costs_nothing() -> void:
	_add_listener(Vector3(0.0, 1.0, 0.0))
	var sound: SoundSet = SoundFixtures.sound()
	sound.layers.append(SoundFixtures.layer())
	sound.layers[0].max_distance = 20.0
	sound.layers[1].max_distance = 40.0
	_pool.play_at(sound, Vector3(0.0, 1.0, -41.0), 1.0)
	assert_eq(_pool.get_on_the_way_count(), 0, "beyond the part that carries farthest")
	assert_eq(_pool.get_playing_count(), 0)
	_pool.play_at(sound, Vector3(0.0, 1.0, -39.0), 1.0)
	assert_eq(_pool.get_on_the_way_count(), 1, "that part is still heard")


func test_sounds_too_far_off_take_no_voice_from_one_that_is_heard() -> void:
	_add_listener(Vector3(0.0, 1.0, 0.0))
	var near: SoundSet = SoundFixtures.sound()
	_pool.play_at(near, Vector3(0.0, 1.0, -2.0), 1.0)
	for index: int in _pool.world_voices * 2:
		_pool.play_at(SoundFixtures.sound(), Vector3(0.0, 1.0, -SoundFixtures.CARRY - 1.0), 1.0)
	_pool._process(10.0)
	assert_eq(_pool.get_playing_count_of(near), 1)
	assert_eq(_pool.get_playing_count(), 1)


func test_how_far_off_is_measured_from_where_the_origin_now_is() -> void:
	_add_listener(Vector3(0.0, 1.0, 0.0))
	WorldOrigin.update_origin(Vector3(600.0, 0.0, 0.0))
	_pool.play_at(SoundFixtures.sound(), Vector3(602.0, 1.0, 0.0), 1.0)
	assert_eq(_pool.get_playing_count(), 1)
