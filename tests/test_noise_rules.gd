extends GutTest
## What a monster makes of a sound, with no scene (NoiseRules, NoiseEar):
## its kind by set id, how far off it is heard in the open and through
## cover, how surely, how badly it is misplaced, and one sound repeated
## close by heard once.

const EXACT: float = 0.0001
const RIFLE: SoundSet = preload("res://src/audio/sets/rifle_fire.tres")
const STEP_DIRT: SoundSet = preload("res://src/audio/sets/footstep_dirt.tres")
const STEP_STONE: SoundSet = preload("res://src/audio/sets/footstep_stone.tres")
const IMPACT_METAL: SoundSet = preload("res://src/audio/sets/impact_metal.tres")
const FLY_BY: SoundSet = preload("res://src/audio/sets/round_fly_by.tres")
const HERE: Vector3 = Vector3(600.0, 0.0, -600.0)
const SEED: int = (13 << 40) + 7
const DRAWS: int = 200

var _settings: PerceptionSettings


func before_each() -> void:
	_settings = MonsterFixtures.ashmaw().perception


func test_sounds_are_told_apart_by_their_sets_id() -> void:
	assert_eq(NoiseRules.classify(RIFLE, _settings), Percept.Kind.THREAT, "gunfire")
	assert_eq(NoiseRules.classify(IMPACT_METAL, _settings), Percept.Kind.THREAT, "a round striking")
	assert_eq(NoiseRules.classify(STEP_DIRT, _settings), Percept.Kind.PRESENCE)
	assert_eq(NoiseRules.classify(STEP_STONE, _settings), Percept.Kind.PRESENCE)
	var bolt: SoundSet = _sound_set(&"rifle_bolt", 10.0)
	assert_eq(NoiseRules.classify(bolt, _settings), Percept.Kind.PRESENCE)
	assert_eq(NoiseRules.classify(FLY_BY, _settings), Percept.Kind.NONE, "too slight to hear")
	assert_eq(NoiseRules.classify(null, _settings), Percept.Kind.NONE)


func test_the_packs_own_noises_are_not_listened_to_but_its_howl_is() -> void:
	assert_eq(NoiseRules.classify(_sound_set(&"ashmaw_howl", 60.0), _settings), Percept.Kind.CALL)
	for id: StringName in [&"ashmaw_step", &"ashmaw_breath", &"ashmaw_snap", &"ashmaw_howl_echo"]:
		assert_eq(NoiseRules.classify(_sound_set(id, 20.0), _settings), Percept.Kind.NONE, id)
	assert_eq(NoiseRules.classify(_sound_set(&"ashmaw_howl", 0.0), _settings), Percept.Kind.NONE)
	var no_prefix: PerceptionSettings = _settings.duplicate()
	no_prefix.threat_prefixes = PackedStringArray([""])
	assert_eq(NoiseRules.classify(STEP_DIRT, no_prefix), Percept.Kind.PRESENCE, "an empty prefix")


func test_a_rifle_shot_carries_210_m_in_the_open_and_94_through_cover() -> void:
	var open: float = NoiseRules.reach(RIFLE, 1.0, _settings)
	assert_almost_eq(open, 210.0, EXACT)
	assert_almost_eq(NoiseRules.occluded_reach(open, _settings), 94.5, EXACT)
	assert_almost_eq(NoiseRules.reach(RIFLE, 0.5, _settings), 105.0, EXACT, "half as loud")


func test_a_footstep_on_dirt_is_heard_at_19_6_m() -> void:
	assert_almost_eq(NoiseRules.reach(STEP_DIRT, 1.0, _settings), 19.6, EXACT)
	assert_eq(NoiseRules.reach(STEP_DIRT, 0.0, _settings), 0.0)


func test_how_sure_it_is_of_each_kind() -> void:
	assert_almost_eq(NoiseRules.certainty(Percept.Kind.THREAT, _settings), 0.8, EXACT)
	assert_almost_eq(NoiseRules.certainty(Percept.Kind.PRESENCE, _settings), 0.4, EXACT)
	assert_almost_eq(NoiseRules.certainty(Percept.Kind.CALL, _settings), 0.6, EXACT)
	assert_eq(NoiseRules.certainty(Percept.Kind.NONE, _settings), 0.0)


func test_a_sound_is_misplaced_by_at_most_2_m_or_8_percent_of_its_distance() -> void:
	assert_almost_eq(NoiseRules.error_radius(10.0, _settings), 2.0, EXACT)
	assert_almost_eq(NoiseRules.error_radius(25.0, _settings), 2.0, EXACT)
	assert_almost_eq(NoiseRules.error_radius(100.0, _settings), 8.0, EXACT)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	for distance: float in [5.0, 60.0, 180.0]:
		var furthest: float = 0.0
		for draw: int in DRAWS:
			var off: Vector3 = NoiseRules.misplacement(distance, rng, _settings)
			assert_eq(off.y, 0.0, "on the ground")
			furthest = maxf(furthest, off.length())
		var limit: float = maxf(2.0, 0.08 * distance)
		assert_lte(furthest, limit + EXACT, "within %.1f m at %.0f m" % [limit, distance])
		assert_gt(furthest, 0.8 * limit, "spread over the disc at %.0f m" % distance)


func test_an_ear_misplaces_sounds_the_same_way_for_the_same_monster() -> void:
	var ear: NoiseEar = NoiseEar.new(SEED)
	var again: NoiseEar = NoiseEar.new(SEED)
	var other: NoiseEar = NoiseEar.new(SEED + 1)
	var differs: bool = false
	for draw: int in 10:
		var off: Vector3 = ear.misplacement(40.0, _settings)
		assert_eq(off, again.misplacement(40.0, _settings), "seeded by the monster's id")
		differs = differs or not off.is_equal_approx(other.misplacement(40.0, _settings))
	assert_true(differs, "another monster places them otherwise")


func test_one_sound_repeated_close_by_is_heard_once() -> void:
	var ear: NoiseEar = NoiseEar.new(SEED)
	assert_true(ear.admits(&"rifle_fire", HERE, 1.0, _settings))
	assert_false(ear.admits(&"rifle_fire", HERE + Vector3(2.9, 0.0, 0.0), 1.1, _settings))
	assert_false(ear.admits(&"rifle_fire", HERE, 1.24, _settings), "within 0.25 s")
	assert_true(ear.admits(&"impact_dirt", HERE, 1.1, _settings), "another set")
	var further: Vector3 = HERE + Vector3(3.1, 0.0, 0.0)
	assert_true(ear.admits(&"rifle_fire", further, 1.1, _settings), "3.1 m off")
	assert_true(ear.admits(&"rifle_fire", HERE, 1.26, _settings), "0.26 s after the first")
	assert_false(ear.admits(&"rifle_fire", HERE, 1.4, _settings), "the window runs from 1.26")


func test_a_burst_of_fire_is_heard_once_each_0_3_s() -> void:
	var ear: NoiseEar = NoiseEar.new(SEED)
	var heard: int = 0
	for round_index: int in 20:
		if ear.admits(&"rifle_fire", HERE, round_index * 0.1, _settings):
			heard += 1
	assert_eq(heard, 7, "2 s of fire at 10 rounds a second, one each 0.3 s")


func _sound_set(id: StringName, hearing_radius: float) -> SoundSet:
	var sound: SoundSet = SoundFixtures.sound(id)
	sound.hearing_radius = hearing_radius
	return sound
