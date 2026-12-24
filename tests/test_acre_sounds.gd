extends GutTest
## The sounds Chapter 2 adds: that each is still called what others know it
## by, is heard by the blind ones as far as was agreed, and is the length its
## moment needs. How they sound no test can say.

const SETS_FOLDER: String = "res://src/audio/sets"
## How far away an animal hears each at full loudness, m: what makes tiles
## dangerous and tin worth shooting at.
const HEARD_TO: Dictionary[StringName, float] = {
	&"footstep_tile": 18.0, &"impact_tin": 120.0, &"impact_tin_roof": 160.0, &"impact_tin_loose": 160.0,
	&"impact_tile": 30.0, &"wind_gust": 0.0, &"marker_raise": 10.0, &"marker_lift": 10.0, &"coat_cloth": 0.0,
	&"note_paper": 0.0, &"dress_wound": 3.0, &"ashmaw_dig": 20.0,
}
## An animal digs a stroke this often, s: src/enemies has nine to a bout.
const STROKE_SECONDS: float = 0.3


func _set_named(id: StringName) -> SoundSet:
	return load(SETS_FOLDER.path_join("%s.tres" % id)) as SoundSet


func test_each_keeps_its_name_and_its_reach_and_is_layered() -> void:
	for id: StringName in HEARD_TO:
		var sound: SoundSet = _set_named(id)
		assert_eq(sound.id, id)
		assert_eq(sound.hearing_radius, HEARD_TO[id], "%s is heard so far" % id)
		assert_gt(sound.layers.size(), 1, "%s is more than one recording deep" % id)
		assert_eq(sound.get_problems(), PackedStringArray(), "%s is sound" % id)


func test_a_man_is_heard_all_the_while_he_is_lifted() -> void:
	var feel: FieldMarkerFeel = load("res://src/story/props/field_marker_feel.tres")
	assert_almost_eq(_longest(_set_named(&"marker_lift")), feel.raise_seconds, 0.3)


func test_a_falling_man_is_quieter_than_a_shot() -> void:
	# What that comes to in dB(A), tests/manual/acre_sounds_capture.sh measures.
	var fall: SoundLayer = _set_named(&"standing_man_fall").layers[0]
	assert_lte(fall.volume_db, -4.0)
	assert_lte(fall.full_volume_distance, 3.0)


func test_tin_rings_on_and_a_tile_cracks_dry() -> void:
	assert_gt(_longest(_set_named(&"impact_tin")), 2.0)
	assert_gt(_longest(_set_named(&"impact_tin_roof")), 2.0)
	assert_lt(_longest(_set_named(&"footstep_tile")), 0.5)


func test_a_stroke_of_digging_is_over_before_the_next() -> void:
	# Its scoop and its claws; what trembles beside it may run on.
	var dig: SoundSet = _set_named(&"ashmaw_dig")
	for layer: SoundLayer in dig.layers.slice(0, 2):
		for stream: AudioStream in layer.streams:
			assert_lt(stream.get_length(), STROKE_SECONDS, stream.resource_path)


func test_players_hear_the_tin_wherever_an_animal_does() -> void:
	# Or a crew would see them run and not know at what.
	for id: StringName in [&"impact_tin", &"impact_tin_roof"] as Array[StringName]:
		var sound: SoundSet = _set_named(id)
		assert_gt(sound.carry_distance(), sound.hearing_radius * 1.8, "%s carries" % id)


func test_no_crack_is_lost_in_the_engines_fade_in() -> void:
	# It fades a sound in the world in over its first block, up to 17 ms.
	for id: StringName in [&"footstep_tile", &"impact_tile", &"impact_tin", &"impact_tin_roof"] as Array[StringName]:
		for stream: AudioStream in _set_named(id).layers[0].streams:
			var recording: FileAccess = FileAccess.open(stream.resource_path, FileAccess.READ)
			var loudest: int = 0
			recording.seek(44)
			for sample: int in roundi(0.015 * 44100.0):
				loudest = maxi(loudest, absi((recording.get_16() ^ 0x8000) - 0x8000))
			assert_lt(loudest, 300, "%s begins late enough" % stream.resource_path)


func _longest(sound: SoundSet) -> float:
	var longest: float = 0.0
	for layer: SoundLayer in sound.layers:
		for stream: AudioStream in layer.streams:
			longest = maxf(longest, stream.get_length())
	return longest
