extends GutTest

const PICKS: int = 300

var _picker: SoundPicker


func before_each() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	_picker = SoundPicker.new(rng)


func test_the_same_recording_never_plays_twice_running() -> void:
	for count: int in [2, 3, 5]:
		var layer: SoundLayer = SoundFixtures.layer(count)
		var last: int = -1
		for pick: int in PICKS:
			var chosen: int = _picker.pick(layer)
			assert_between(chosen, 0, count - 1)
			if chosen == last:
				fail_test("recording %d of %d played twice running" % [chosen, count])
				return
			last = chosen
	pass_test("no immediate repeats")


func test_every_recording_plays_once_before_any_comes_round_again() -> void:
	var layer: SoundLayer = SoundFixtures.layer(5)
	for time_round: int in 20:
		var played: Dictionary[int, bool] = {}
		for pick: int in 5:
			played[_picker.pick(layer)] = true
		assert_eq(played.size(), 5, "all five within one time round")


func test_a_layer_of_one_plays_that_one_and_an_empty_layer_nothing() -> void:
	assert_eq(_picker.pick(SoundFixtures.layer(1)), 0)
	assert_eq(_picker.pick(SoundFixtures.layer(1)), 0)
	assert_eq(_picker.pick(SoundFixtures.layer(0)), -1)


func test_each_layer_is_followed_on_its_own() -> void:
	var first: SoundLayer = SoundFixtures.layer(3)
	var second: SoundLayer = SoundFixtures.layer(3)
	var seen_first: Dictionary[int, bool] = {}
	var seen_second: Dictionary[int, bool] = {}
	for pick: int in 3:
		seen_first[_picker.pick(first)] = true
		seen_second[_picker.pick(second)] = true
	assert_eq(seen_first.size(), 3)
	assert_eq(seen_second.size(), 3)


func test_pitch_stays_within_the_layers_variation_around_its_own_pitch() -> void:
	var layer: SoundLayer = SoundFixtures.layer()
	layer.pitch_semitones = -12.0
	layer.pitch_variation_semitones = 2.0
	var lowest: float = INF
	var highest: float = -INF
	for pick: int in PICKS:
		var scale: float = _picker.pitch_scale(layer)
		lowest = minf(lowest, scale)
		highest = maxf(highest, scale)
	assert_gt(lowest, pow(2.0, -14.0 / 12.0) - 0.0001)
	assert_lt(highest, pow(2.0, -10.0 / 12.0) + 0.0001)
	assert_gt(highest - lowest, 0.05, "and it does vary")
	layer.pitch_semitones = 0.0
	layer.pitch_variation_semitones = 0.0
	assert_almost_eq(_picker.pitch_scale(layer), 1.0, 0.0001, "as recorded")


func test_level_is_the_sets_plus_the_layers_within_its_variation() -> void:
	var layer: SoundLayer = SoundFixtures.layer()
	layer.volume_db = -6.0
	layer.volume_variation_db = 2.0
	var lowest: float = INF
	var highest: float = -INF
	for pick: int in PICKS:
		var level: float = _picker.volume_db(layer, -4.0)
		lowest = minf(lowest, level)
		highest = maxf(highest, level)
	assert_between(lowest, -12.0, -11.0)
	assert_between(highest, -9.0, -8.0)
