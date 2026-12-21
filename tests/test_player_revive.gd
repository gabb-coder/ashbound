extends HealthCase
## Revives judged by the host (this peer, offline): who may start one, what
## it raises, when it is done, and everything that stops it.

const REVIVER: int = 5
const TARGET: int = 6
const BYSTANDER: int = 7
const UNKNOWN: int = 99
## Inside the host's 2.5 m reach of the target, and just outside it, m.
const NEAR: Vector3 = Vector3(2.4, 0.0, 0.0)
const FAR: Vector3 = Vector3(2.6, 0.0, 0.0)


func before_each() -> void:
	super()
	add_teammate(TARGET, LOCAL_AT)
	add_teammate(REVIVER, LOCAL_AT + NEAR)
	add_teammate(BYSTANDER, LOCAL_AT + NEAR)
	put_down(TARGET)
	raised.clear()


func _target() -> PlayerVitals:
	return health.get_vitals(TARGET)


func _ask(reviver: int, holding: bool = true, target: int = TARGET) -> void:
	health._take_revive_request(reviver, target, holding)


func test_a_revive_in_reach_raises_its_sound_then_its_progress() -> void:
	_ask(REVIVER)
	assert_eq(_target().reviver_peer_id, REVIVER)
	assert_almost_eq(_target().revive_started_at, now(), CLOCK_SLACK)
	assert_eq(_target().revive_ends_at, _target().revive_started_at + 4.0)
	assert_eq(raised.entries, [
		[&"noise_made", revive_sound, LOCAL_AT + NEAR, 0.7, REVIVER],
		[&"revive_progress_changed", TARGET, REVIVER, _target().revive_started_at,
			_target().revive_ends_at],
	])


func test_a_finished_revive_ends_its_progress_then_revives_at_30() -> void:
	_ask(REVIVER)
	var ends_at: float = _target().revive_ends_at
	health.advance(ends_at - 0.1)
	assert_true(_target().is_being_revived(), "not yet")
	raised.clear()
	health.advance(ends_at)
	assert_eq(raised.entries, [
		[&"revive_progress_changed", TARGET, 0, 0.0, 0.0],
		[&"player_condition_changed", TARGET, ALIVE, ends_at + 1.5],
		[&"player_revived", TARGET],
		[&"player_health_changed", TARGET, 30.0, 100.0],
	])
	assert_true(health.is_protected(TARGET))


func test_the_reach_is_2_5_metres_feet_to_feet() -> void:
	GameState.set_player_position(REVIVER, LOCAL_AT + FAR)
	_ask(REVIVER)
	assert_false(_target().is_being_revived(), "2.6 m")
	GameState.clear_player_position(BYSTANDER)
	_ask(BYSTANDER)
	assert_false(_target().is_being_revived(), "nowhere known")
	assert_eq(raised.entries, [])
	GameState.set_player_position(REVIVER, LOCAL_AT + NEAR)
	_ask(REVIVER)
	assert_eq(_target().reviver_peer_id, REVIVER, "2.4 m")


func test_only_a_living_player_may_revive_and_only_the_downed() -> void:
	_ask(TARGET)
	assert_false(_target().is_being_revived(), "not themselves")
	_ask(UNKNOWN)
	assert_false(_target().is_being_revived(), "nobody this host knows")
	put_down(BYSTANDER)
	_ask(BYSTANDER)
	assert_false(_target().is_being_revived(), "not while down")
	_ask(REVIVER, true, LOCAL)
	assert_false(health.get_vitals(LOCAL).is_being_revived(), "not the living")
	assert_eq(raised.of(&"revive_progress_changed"), [])


func test_one_reviver_per_target_and_one_target_per_reviver() -> void:
	_ask(REVIVER)
	_ask(BYSTANDER)
	assert_eq(_target().reviver_peer_id, REVIVER, "the first reviver keeps it")
	put_down(LOCAL)
	GameState.set_player_position(LOCAL, LOCAL_AT + NEAR)
	_ask(REVIVER, true, LOCAL)
	assert_false(health.get_vitals(LOCAL).is_being_revived(), "busy with the first")
	assert_eq(raised.of(&"revive_progress_changed").size(), 1)


func test_letting_go_stops_it_but_only_from_its_reviver() -> void:
	_ask(REVIVER)
	_ask(BYSTANDER, false)
	assert_eq(_target().reviver_peer_id, REVIVER)
	_ask(REVIVER, false)
	assert_false(_target().is_being_revived())
	assert_eq(raised.entries.back(), [&"revive_progress_changed", TARGET, 0, 0.0, 0.0])


func test_walking_out_of_reach_stops_it_on_the_next_tick() -> void:
	_ask(REVIVER)
	GameState.set_player_position(REVIVER, LOCAL_AT + FAR)
	health.advance(now())
	assert_false(_target().is_being_revived())
	assert_eq(raised.entries.back(), [&"revive_progress_changed", TARGET, 0, 0.0, 0.0])


func test_the_reviver_going_down_stops_it_on_the_next_tick() -> void:
	_ask(REVIVER)
	put_down(REVIVER)
	assert_true(_target().is_being_revived(), "a hit alone does not stop it")
	health.advance(now())
	assert_false(_target().is_being_revived())


func test_the_reviver_leaving_stops_it() -> void:
	_ask(REVIVER)
	GameState.remove_player(REVIVER)
	assert_false(_target().is_being_revived())
	assert_has(raised.entries, [&"revive_progress_changed", TARGET, 0, 0.0, 0.0])
	_ask(BYSTANDER)
	assert_eq(_target().reviver_peer_id, BYSTANDER, "free for another")


func test_the_target_leaving_stops_it_and_frees_the_reviver() -> void:
	_ask(REVIVER)
	GameState.remove_player(TARGET)
	assert_null(_target())
	assert_has(raised.entries, [&"revive_progress_changed", TARGET, 0, 0.0, 0.0])
	put_down(BYSTANDER)
	_ask(REVIVER, true, BYSTANDER)
	assert_eq(health.get_vitals(BYSTANDER).reviver_peer_id, REVIVER)


func test_the_last_one_up_leaving_cuts_every_bleed_out() -> void:
	put_down(LOCAL)
	GameState.remove_player(REVIVER)
	assert_almost_eq(_target().timer_ends_at - now(), 30.0, CLOCK_SLACK * 2.0, "one still up")
	GameState.remove_player(BYSTANDER)
	assert_almost_eq(_target().timer_ends_at - now(), 8.0, CLOCK_SLACK)
	assert_almost_eq(health.get_vitals(LOCAL).timer_ends_at - now(), 8.0, CLOCK_SLACK)


func test_the_hosts_own_player_revives_through_request_revive() -> void:
	health.request_revive(TARGET, true)
	assert_eq(_target().reviver_peer_id, LOCAL)
	health.request_revive(TARGET, false)
	assert_false(_target().is_being_revived())
