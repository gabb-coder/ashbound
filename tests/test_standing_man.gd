extends StoryLevelCase
## The three Standing Men: which drone is who, how they fall and rise in the
## story, how their hum sinks, and that free roam gets its drones back.

const CORRIE: StringName = &"corrie"
const TAM: StringName = &"tam"
const PEG: StringName = &"peg"
const NAMES: Dictionary[StringName, String] = {
	CORRIE: "DummyNear", TAM: "DummyFar", PEG: "DummyBehindWall",
}
const PLATES: Dictionary[StringName, String] = {CORRIE: "CORRIE", TAM: "TAM", PEG: "PEG"}
const SEMITONE: float = 1.0 / 12.0
## How high the middle of a lying one's head may be, m.
const LYING: float = 0.42


func test_each_wraps_the_drone_the_plan_gives_him_and_wears_his_name() -> void:
	for id: StringName in NAMES:
		assert_eq(_man(id).drone.name, StringName(NAMES[id]))
		var plate: Node = _man(id).drone.get_figure().get_node("NamePlate/Name")
		assert_eq((plate as Label3D).text, PLATES[id])
		assert_eq(_man(id).drone.get_damageable().display_name, PLATES[id], "what the feed calls it")


func test_one_shot_down_topples_the_way_the_round_went_and_lies_in_sight() -> void:
	var drone: TargetDummy = _man(CORRIE).drone
	var health: float = drone.get_damageable().health
	Combat.damage_target(drone.get_damageable().target_id, health, &"body", ME, Vector3.RIGHT)
	assert_true(drone.get_figure().visible, "it does not vanish")
	assert_false(drone.get_hum().playing)
	assert_lt(_head_height(CORRIE), 1.7)
	await wait_seconds(1.6)
	var head: Vector3 = _head(CORRIE) - drone.global_position
	assert_gt(head.x, 1.3, "over the edge of its foot, away from the shot")
	assert_lt(head.y, LYING)
	assert_eq(_heard.count(&"standing_man_fall"), 1, "it is heard to land, once")


func test_it_rises_after_two_to_six_seconds() -> void:
	var times: Array[float] = []
	for round_number: int in 12:
		_fell(CORRIE)
		times.append(_timer(CORRIE).time_left)
		Combat.restore_target(_man(CORRIE).drone.get_damageable().target_id)
	for seconds: float in times:
		assert_between(seconds, 1.9, 6.0)
	assert_gt(times.max() - times.min(), 0.5, "not the same each time")


func test_it_is_hauled_up_again_and_stands_as_before() -> void:
	_fell(TAM)
	await wait_seconds(1.6)
	Combat.restore_target(_man(TAM).drone.get_damageable().target_id)
	await wait_seconds(0.5)
	assert_between(_head_height(TAM), 0.4, 1.55, "on its way up")
	await wait_seconds(1.0)
	assert_almost_eq(_head_height(TAM), 1.6, 0.01)
	assert_true(_man(TAM).drone.get_figure().transform.is_equal_approx(Transform3D.IDENTITY))
	assert_true(_man(TAM).drone.get_hum().playing)


func test_one_that_may_not_rise_stays_down_until_it_may() -> void:
	_man(CORRIE).set_may_rise(false)
	_fell(CORRIE)
	assert_true(_timer(CORRIE).is_stopped())
	_man(CORRIE).set_may_rise(true)
	assert_between(_timer(CORRIE).time_left, 1.9, 6.0)


func test_peg_falls_three_times_and_the_last_is_for_good() -> void:
	var falls: Array[float] = []
	var began: float = NetManager.local_time()
	_peg().get_damageable().died.connect(
		func() -> void: falls.append(NetManager.local_time() - began)
	)
	Story.change({&"cue.peg_falls": StoryCue.FIRED})
	await wait_seconds(2.5)
	assert_eq(Story.state.flag(PEG), &"up", "not yet for good")
	await wait_seconds(5.5)
	assert_eq(falls.size(), 3)
	assert_almost_eq(falls[0], 0.0, 0.2)
	assert_almost_eq(falls[1], 3.5, 0.4, "down 1.5 s, up 2 s")
	assert_almost_eq(falls[2], 7.0, 0.6)
	assert_eq(Story.state.flag(PEG), &"down")
	assert_true(_timer(PEG).is_stopped())
	assert_false(_man(PEG).drone.may_rise)


func test_a_player_who_shoots_peg_in_between_only_brings_the_next_fall_forward() -> void:
	Story.change({&"cue.peg_falls": StoryCue.FIRED})
	await wait_seconds(1.9)
	assert_true(_man(PEG).is_standing())
	_fell(PEG)
	await wait_seconds(2.0)
	assert_true(_man(PEG).is_standing(), "that was the second")
	_fell(PEG)
	await wait_physics_frames(3)
	assert_eq(Story.state.flag(PEG), &"down", "and that the third")


## The director tells her to fall in the same tick as the cue.
func test_being_told_as_well_makes_no_fourth_fall() -> void:
	var falls: Array[int] = [0]
	_peg().get_damageable().died.connect(func() -> void: falls[0] += 1)
	Story.change({&"cue.peg_falls": StoryCue.FIRED})
	_man(PEG).fall_on_cue()
	await wait_seconds(8.0)
	assert_eq(falls[0], 3)
	assert_eq(Story.state.flag(PEG), &"down")


func test_peg_is_found_lying_by_whoever_comes_later() -> void:
	Story.change({PEG: &"down", &"lying.peg": Vector3.RIGHT})
	_heard.clear()
	_enter_yard()
	assert_false(_man(PEG).is_standing())
	assert_gt(_head(PEG).x - _peg().global_position.x, 1.3, "as she fell")
	assert_lt(_head_height(PEG), LYING)
	assert_true(_peg().get_figure().visible)
	assert_eq(_heard.size(), 0, "she fell long ago")
	await wait_seconds(0.3)
	assert_false(_man(PEG).is_standing())
	assert_true(_man(CORRIE).is_standing())


func test_the_hum_sinks_a_semitone_with_every_sealed_vent() -> void:
	var hum: LoopingSound = _man(CORRIE).drone.get_hum()
	assert_eq(hum.pitch_semitones, 0.0)
	_set_lid(&"vent.two", &"lid.a", LONG_AGO)
	assert_eq(hum.pitch_semitones, 0.0, "set is not sealed")
	_seal(&"vent.two", LONG_AGO)
	assert_eq(hum.pitch_semitones, -1.0)
	_seal(&"vent.five", LONG_AGO)
	assert_eq(_man(TAM).drone.get_hum().pitch_semitones, -2.0)
	await wait_seconds(3.0)
	assert_almost_eq(hum.pitch_scale, 2.0 ** (-2.0 * SEMITONE), 0.005)


func test_the_hum_carries_across_the_yard() -> void:
	assert_eq(_man(CORRIE).drone.get_hum().max_distance, 130.0)


func test_free_roam_gets_its_drones_back() -> void:
	var fresh: TargetDummy = (
		load("res://src/enemies/target_dummy.tscn") as PackedScene
	).instantiate()
	add_child_autofree(fresh)
	Story.change({PEG: &"down"})
	_seal(&"vent.two", LONG_AGO)
	var peg: TargetDummy = _peg()
	peg.respawn_seconds = 0.2
	GameState.world_kind = GameState.WorldKind.FREE
	assert_false(peg.get_figure().visible, "down, one is out of sight")
	await wait_seconds(0.5)
	assert_true(peg.get_damageable().is_alive())
	assert_true(peg.get_figure().visible)
	assert_eq(peg.get_figure().transform, Transform3D.IDENTITY)
	assert_null(peg.get_figure().get_node_or_null("NamePlate"))
	assert_eq(peg.get_damageable().display_name, fresh.get_damageable().display_name)
	for property: StringName in [
		&"max_distance", &"unit_size", &"level_db", &"pitch_semitones", &"pitch_scale",
	]:
		assert_eq(peg.get_hum().get(property), fresh.get_hum().get(property), property)


func test_topple_is_the_same_at_any_frame_rate() -> void:
	var angles: Array[float] = []
	for rate: float in [30.0, 144.0]:
		var topple: Topple = Topple.new(FEEL)
		topple.fall()
		for tick: int in int(rate * 0.6):
			topple.step(1.0 / rate)
		angles.append(topple.angle)
	assert_almost_eq(angles[0], angles[1], 0.03)
	assert_between(angles[0], 0.2, 1.5, "still going over")


func _man(id: StringName) -> StandingMan:
	return _level.get_place(id) as StandingMan


func _peg() -> TargetDummy:
	return _man(PEG).drone


func _timer(id: StringName) -> Timer:
	return _man(id).drone.get_node("RespawnTimer") as Timer


func _fell(id: StringName) -> void:
	var damageable: Damageable = _man(id).drone.get_damageable()
	Combat.damage_target(damageable.target_id, damageable.health, &"body", ME, Vector3.FORWARD)


func _head(id: StringName) -> Vector3:
	return (_man(id).drone.get_figure().get_node("Head") as Node3D).global_position


func _head_height(id: StringName) -> float:
	return _head(id).y
