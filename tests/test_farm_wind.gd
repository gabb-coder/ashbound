extends GutTest
## The wind over Cold Acre blows when the barn's roof bangs, the same for
## everyone, and only once the story says so.

const WIND_SCENE: PackedScene = preload("res://src/world/story/farm_wind.tscn")
const ROOF: RoofBangSettings = preload("res://src/world/story/roof_bang_settings.tres")
const BEGAN: float = 40.0
const STEP: float = 0.1

var _wind: FarmWind
var _gusts: Array[float] = []
var _places: Dictionary[Vector3, bool] = {}
var _now: float = 0.0


func before_each() -> void:
	_gusts.clear()
	_places.clear()
	EventBus.noise_made.connect(_on_noise)
	_wind = WIND_SCENE.instantiate()
	add_child_autofree(_wind)
	_wind.set_process(false)


func after_each() -> void:
	EventBus.noise_made.disconnect(_on_noise)
	GameState.world_kind = GameState.WorldKind.FREE
	Story.state = StoryState.new()


func _on_noise(sound: SoundSet, at: Vector3, _loudness: float, _peer: int) -> void:
	if sound.id == &"wind_gust":
		_gusts.append(_now)
		_places[at] = true


func _blow(from: float, to: float) -> void:
	for tick: int in int((to - from) / STEP):
		_now = from + tick * STEP
		_wind._look(_now, BEGAN, STEP)


func _at(now: float) -> float:
	return FarmWind.strength_at(now, BEGAN, _wind.settings, ROOF)


func _loops() -> Array[Node]:
	return _wind.loops.get_children()


## When each gust's first bang comes.
func _first_bangs(until: float) -> Array[float]:
	var firsts: Array[float] = []
	var last: float = -INF
	for bang: Vector2 in RoofBang.between(BEGAN - 1.0, until, BEGAN, true, ROOF):
		if bang.x - last > 2.0:
			firsts.append(bang.x)
		last = bang.x
	return firsts


func test_it_gets_up_and_blows_hardest_as_the_roof_bangs() -> void:
	assert_eq(_at(BEGAN), 0.0)
	assert_eq(_at(BEGAN - 3.0), 0.0)
	assert_eq(FarmWind.strength_at(5.0, INF, _wind.settings, ROOF), 0.0)
	var bangs: Array[Vector2] = RoofBang.between(BEGAN + 20.0, BEGAN + 120.0, BEGAN, true, ROOF)
	for index: int in range(1, bangs.size()):
		var bang: Vector2 = bangs[index]
		assert_gt(_at(bang.x), 0.8, "at a bang")
		if bang.x - bangs[index - 1].x > 4.5:
			var lull: float = _at(bang.x - _wind.settings.gust_comes_before - 0.05)
			assert_almost_eq(lull, _wind.settings.lull_strength, 0.01, "in the lull before it")
	for tick: int in 1200:
		assert_between(_at(BEGAN + tick * STEP), 0.0, 1.0)


func test_a_gust_goes_by_ahead_of_each_first_bang_and_only_then() -> void:
	_blow(BEGAN, BEGAN + 100.0)
	var firsts: Array[float] = _first_bangs(BEGAN + 100.0 + _wind.settings.gust_comes_before - STEP)
	assert_eq(_gusts.size(), firsts.size())
	assert_almost_eq(_gusts[0], BEGAN, 0.11, "the first comes with the cue")
	for index: int in range(1, firsts.size()):
		assert_almost_eq(firsts[index] - _gusts[index], _wind.settings.gust_comes_before, 0.11)
	assert_gt(_places.size(), 1, "not always from one side")


func test_one_who_joins_late_has_the_same_wind_and_no_old_gusts() -> void:
	var late: float = BEGAN + 50.0
	_blow(late, late + 0.5)
	assert_eq(_wind.get_strength(), _at(_now))
	assert_lt(_gusts.size(), 2)
	for loop: LoopingSound in _loops():
		assert_true(loop.playing)


func test_the_loops_follow_it_and_stop_when_the_story_moves_on() -> void:
	_blow(BEGAN, BEGAN + 10.0)
	var loop: LoopingSound = _loops()[0]
	var by: FarmWindSettings = _wind.settings
	assert_eq(loop.level_db, lerpf(by.quietest_db, by.loudest_db, _wind.get_strength()))
	assert_eq((loop.stream as AudioStreamWAV).loop_mode, AudioStreamWAV.LOOP_FORWARD)
	_wind._look(_now, INF, STEP)
	assert_true(loop.playing, "it dies down")
	for tick: int in 25:
		_wind._look(_now, INF, STEP)
	assert_eq(_wind.get_strength(), 0.0)
	assert_false(loop.playing)


func test_it_waits_for_the_cue() -> void:
	assert_eq(FarmWind._started_at(), INF, "free roam has none")
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryChapters.prepared(&"ch2")
	assert_eq(FarmWind._started_at(), INF)
	Story.state.apply({&"cue.wind": StoryCue.FIRED, &"cue.wind.at": 12.0})
	assert_eq(FarmWind._started_at(), 12.0)
	_wind.set_process(true)
	Story.state.apply({&"cue.wind.at": NetManager.session_time() - 20.0})
	await wait_seconds(0.3)
	assert_true((_loops()[0] as LoopingSound).playing)
	assert_gt((_loops()[0] as LoopingSound).volume_db, -40.0)


func test_a_guest_whose_clock_is_not_set_hears_none_yet() -> void:
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryChapters.prepared(&"ch2")
	Story.state.apply({&"cue.wind": StoryCue.FIRED, &"cue.wind.at": 12.0})
	NetManager._is_client = true
	multiplayer.multiplayer_peer = GuestPeer.new()
	NetManager.clock.reset()
	assert_eq(FarmWind._started_at(), INF)
	NetManager._is_client = false
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
