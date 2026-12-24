extends GutTest

const SETS_FOLDER: String = "res://src/audio/sets"
const AUDIO_FOLDER: String = "res://assets/audio"
## Recordings played some other way than through a set.
const NOT_IN_A_SET: Array[String] = [
	"res://assets/audio/drone/hum.wav", "res://assets/audio/story/vent_fire.wav",
	"res://assets/audio/story/wind_bed.wav",
]


func _all_sets() -> Array[SoundSet]:
	var sets: Array[SoundSet] = []
	for file: String in DirAccess.get_files_at(SETS_FOLDER):
		if file.ends_with(".tres"):
			sets.append(load(SETS_FOLDER.path_join(file)))
	return sets


func _recordings_under(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".wav") or file.ends_with(".ogg"):
			found.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(_recordings_under(folder.path_join(sub)))
	return found


func test_loudness_scales_level_and_how_far_it_carries() -> void:
	var sound: SoundSet = SoundFixtures.sound()
	sound.quietest_db = -12.0
	sound.hearing_radius = 40.0
	assert_almost_eq(sound.level_db(1.0), 0.0, 0.0001)
	assert_almost_eq(sound.level_db(0.5), -6.0, 0.0001)
	assert_almost_eq(sound.level_db(0.0), -12.0, 0.0001)
	assert_almost_eq(sound.level_db(3.0), 0.0, 0.0001, "never louder than recorded")
	assert_almost_eq(sound.hearing_distance(1.0), 40.0, 0.0001)
	assert_almost_eq(sound.hearing_distance(0.25), 10.0, 0.0001)
	assert_almost_eq(sound.hearing_distance(0.0), 0.0, 0.0001)


func test_a_set_reports_what_is_wrong_with_it() -> void:
	assert_eq(SoundFixtures.sound().get_problems().size(), 0, "a sound set is sound")
	var thin: SoundSet = SoundFixtures.sound(&"thin", SoundSet.MIN_VARIATIONS - 1)
	assert_eq(thin.get_problems().size(), 1, "too few recordings")
	var unnamed: SoundSet = SoundFixtures.sound(&"")
	assert_eq(unnamed.get_problems().size(), 1, "no id")
	var empty: SoundSet = SoundSet.new()
	empty.id = &"empty"
	assert_eq(empty.get_problems().size(), 1, "no layers")
	var holed: SoundSet = SoundFixtures.sound(&"holed")
	holed.layers[0].streams[1] = null
	assert_eq(holed.get_problems().size(), 1, "a missing recording")


func test_every_set_in_the_game_is_sound() -> void:
	var sets: Array[SoundSet] = _all_sets()
	assert_gt(sets.size(), 15, "the game has its sounds")
	for sound: SoundSet in sets:
		assert_eq(
			sound.get_problems(), PackedStringArray(), "%s has no problems" % sound.resource_path
		)
		assert_eq(String(sound.id), sound.resource_path.get_file().get_basename())
		for layer: SoundLayer in sound.layers:
			assert_gt(layer.max_distance, layer.full_volume_distance, "%s fades with distance" % sound.id)
			for stream: AudioStream in layer.streams:
				assert_true(
					stream.resource_path.begins_with(AUDIO_FOLDER),
					"%s keeps its recordings under assets/audio" % sound.id
				)


func test_every_recording_is_used_and_has_its_licence_beside_it() -> void:
	var used: Dictionary[String, bool] = {}
	for sound: SoundSet in _all_sets():
		for layer: SoundLayer in sound.layers:
			for stream: AudioStream in layer.streams:
				used[stream.resource_path] = true
	var unused: Array[String] = []
	for path: String in _recordings_under(AUDIO_FOLDER):
		if not used.has(path) and not NOT_IN_A_SET.has(path):
			unused.append(path)
	assert_eq(unused, [] as Array[String], "no recording is left lying about")
	var licence: String = FileAccess.get_file_as_string(AUDIO_FOLDER.path_join("README.md"))
	assert_string_contains(licence, "CC0")
	for path: String in _recordings_under(AUDIO_FOLDER):
		var prefix: String = path.get_file().get_basename().rstrip("0123456789").trim_suffix("_")
		var named: String = path.get_base_dir().trim_prefix(AUDIO_FOLDER + "/").path_join(prefix)
		if not licence.contains(named):
			fail_test("%s is not accounted for in assets/audio/README.md" % named)
			return


func test_a_set_carries_as_far_as_its_farthest_part() -> void:
	var sound: SoundSet = SoundFixtures.sound()
	sound.layers.append(SoundFixtures.layer())
	sound.layers[0].max_distance = 35.0
	sound.layers[1].max_distance = 90.0
	assert_eq(sound.carry_distance(), 90.0)
	sound.layers[0].max_distance = 0.0
	assert_eq(sound.carry_distance(), INF, "0 is no limit to the engine")
	assert_eq(SoundSet.new().carry_distance(), 0.0, "nothing to hear")
