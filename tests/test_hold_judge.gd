extends HandsCase
## The host's word on what players hold E on: who may, for how long, and what
## is kept of it. Players are roster entries with a position; time is given.

const A: int = 2
const B: int = 3
const LID: StringName = &"take.lid.a"
const PACK: StringName = &"pack.vent.two"

var judge: HoldJudge


func before_each() -> void:
	super()
	judge = yard.judge
	# Time passes only where a test says so.
	judge.set_physics_process(false)
	add_teammate(A, HoldYard.LID_AT)
	add_teammate(B, HoldYard.LID_AT)


func _at_vent(peer_id: int, away: float = 0.0) -> void:
	GameState.set_player_position(peer_id, HoldYard.VENT_AT + Vector3.RIGHT * away)


func _set_lid_on_vent() -> void:
	Story.change({HoldYard.VENT: StoryState.LID_SET})


func test_work_is_shared_out_over_whoever_is_at_it() -> void:
	var work: HoldWork = HoldWork.new(12.0, 0.25, 100.0)
	work.set_peers([A], 100.0)
	assert_almost_eq(work.ends_at(), 109.0, 0.001)
	assert_almost_eq(work.started_at(), 97.0, 0.001, "As if done from the start")
	work.set_peers([A, B], 103.0)
	assert_almost_eq(work.share_at(103.0), 0.5, 0.001)
	assert_almost_eq(work.ends_at(), 106.0, 0.001, "Twice as fast from then on")
	work.set_peers([B], 104.5)
	assert_almost_eq(work.share_at(104.5), 0.75, 0.001)
	assert_almost_eq(work.ends_at(), 107.5, 0.001)
	work.set_peers([], 105.5)
	assert_almost_eq(work.share_at(500.0), 0.75 + 1.0 / 12.0, 0.001, "Nobody, nothing more")
	assert_false(work.is_done(500.0))


func test_a_hold_runs_its_time_and_finishes_once() -> void:
	ask(A, LID)
	var hold: StoryHold = Story.get_hold(LID)
	assert_eq(hold.peer_ids, PackedInt32Array([A]))
	assert_almost_eq(hold.ends_at - hold.started_at, HoldYard.TAKE_SECONDS, 0.001)
	judge.review(hold.ends_at - 0.01)
	assert_eq(yard.finished, [])
	judge.review(hold.ends_at)
	assert_eq(yard.finished, [[LID, PackedInt32Array([A])]])
	assert_null(Story.get_hold(LID))
	assert_eq(Story.carried_by(A), &"lid.a")
	judge.review(hold.ends_at + 10.0)
	assert_eq(yard.finished.size(), 1)


func test_letting_go_early_does_nothing() -> void:
	ask(A, LID)
	var ends_at: float = Story.get_hold(LID).ends_at
	ask(A, LID, false)
	assert_null(Story.get_hold(LID))
	judge.review(ends_at + 1.0)
	assert_eq(yard.finished, [])


func test_only_from_near_with_a_margin_for_lag() -> void:
	var thing: Holdable = yard.get_thing(LID)
	var margin: float = judge.settings.reach_margin
	thing.position = Vector3(0.0, 1.4, 0.0)
	GameState.set_player_position(A, Vector3.RIGHT * (thing.reach + margin + 0.1))
	ask(A, LID)
	assert_eq(holders(LID), PackedInt32Array())
	GameState.set_player_position(A, Vector3.RIGHT * (thing.reach + margin - 0.1))
	judge.review(now())
	assert_eq(holders(LID), PackedInt32Array([A]), "Taken up on coming near, still asking")
	GameState.set_player_position(A, Vector3.RIGHT * 9.0)
	judge.review(now())
	assert_eq(holders(LID), PackedInt32Array(), "Walked off")


func test_only_while_up_and_not_reviving() -> void:
	ask(A, LID)
	put_down(A)
	assert_eq(holders(LID), PackedInt32Array(), "Fell at it")
	ask(A, LID)
	assert_eq(holders(LID), PackedInt32Array(), "Asked while down")
	ask(B, LID)
	assert_eq(holders(LID), PackedInt32Array([B]))
	health._take_revive_request(B, A, true)
	assert_eq(health.revive_target_of(B), A)
	judge.review(now())
	assert_eq(holders(LID), PackedInt32Array(), "A friend comes first")


func test_no_more_at_it_than_it_takes_and_the_next_one_waits() -> void:
	ask(A, LID)
	ask(B, LID)
	assert_eq(holders(LID), PackedInt32Array([A]))
	ask(A, LID, false)
	assert_eq(holders(LID), PackedInt32Array([B]), "Who still asks is next")


func test_one_hold_a_player() -> void:
	yard.get_thing(&"take.lid.b").position = HoldYard.LID_AT
	ask(A, LID)
	ask(A, &"take.lid.b")
	assert_eq(holders(LID), PackedInt32Array())
	assert_eq(holders(&"take.lid.b"), PackedInt32Array([A]))


func test_one_lid_a_player() -> void:
	give(A, &"lid.a")
	yard.get_thing(&"take.lid.b").position = HoldYard.LID_AT
	ask(A, &"take.lid.b")
	assert_eq(holders(&"take.lid.b"), PackedInt32Array())


func test_the_thing_itself_may_refuse() -> void:
	yard.get_thing(LID).is_open_to = func(peer_id: int) -> bool: return peer_id == B
	ask(A, LID)
	assert_eq(holders(LID), PackedInt32Array())
	ask(B, LID)
	assert_eq(holders(LID), PackedInt32Array([B]))


func test_two_at_it_are_twice_as_fast_and_what_is_done_is_kept() -> void:
	_set_lid_on_vent()
	_at_vent(A)
	_at_vent(B)
	ask(A, PACK)
	var alone: float = Story.get_hold(PACK).ends_at
	ask(B, PACK)
	var both: StoryHold = Story.get_hold(PACK)
	assert_eq(both.peer_ids, PackedInt32Array([A, B]))
	assert_almost_eq(both.ends_at - now(), (alone - now()) / 2.0, CLOCK_SLACK)
	_at_vent(B, 20.0)
	judge.review(both.started_at + HoldYard.PACK_SECONDS / 4.0)
	assert_eq(holders(PACK), PackedInt32Array([A]))
	assert_almost_eq(Story.state.get_value(HoldYard.PACKED), 0.5, 0.03)
	var left: StoryHold = Story.get_hold(PACK)
	var halfway: float = both.started_at + HoldYard.PACK_SECONDS / 4.0
	assert_almost_eq(left.ends_at - halfway, HoldYard.PACK_SECONDS / 2.0, 0.05)
	assert_almost_eq(left.started_at, left.ends_at - HoldYard.PACK_SECONDS, 0.001)
	_at_vent(A, 20.0)
	judge.review(halfway + HoldYard.PACK_SECONDS / 4.0)
	assert_almost_eq(Story.state.get_value(HoldYard.PACKED), 0.75, 0.03)
	_at_vent(A)
	judge.review(halfway + 50.0)
	var again: StoryHold = Story.get_hold(PACK)
	assert_almost_eq(again.ends_at - (halfway + 50.0), HoldYard.PACK_SECONDS / 4.0, 0.06)


func test_both_who_finish_it_are_named_and_have_to_press_again() -> void:
	_set_lid_on_vent()
	_at_vent(A)
	_at_vent(B)
	ask(A, PACK)
	ask(B, PACK)
	judge.review(Story.get_hold(PACK).ends_at)
	assert_eq(yard.finished, [[PACK, PackedInt32Array([A, B])]])
	assert_eq(Story.state.flag(HoldYard.VENT), StoryState.LID_LIDDED)
	_set_lid_on_vent()
	judge.review(now())
	assert_eq(holders(PACK), PackedInt32Array())


func test_who_leaves_is_off_it_and_the_other_goes_on() -> void:
	_set_lid_on_vent()
	_at_vent(A)
	_at_vent(B)
	ask(A, PACK)
	ask(B, PACK)
	GameState.remove_player(A)
	assert_eq(holders(PACK), PackedInt32Array([B]))
	judge.review(now())
	assert_eq(holders(PACK), PackedInt32Array([B]))


func test_a_thing_that_goes_ends_its_hold() -> void:
	ask(A, LID)
	yard.get_thing(LID).free()
	judge.review(now())
	assert_null(Story.get_hold(LID))


func test_setting_takes_a_lid_in_the_hands() -> void:
	_at_vent(A)
	ask(A, &"set.vent.two")
	assert_eq(holders(&"set.vent.two"), PackedInt32Array())
	give(A)
	judge.review(now())
	assert_eq(holders(&"set.vent.two"), PackedInt32Array([A]))
	judge.review(now() + HoldYard.SET_SECONDS + 0.1)
	assert_eq(Story.carried_by(A), &"")
	assert_eq(Story.state.flag(HoldYard.VENT), StoryState.LID_SET)


func test_a_lid_is_put_down_ahead_on_the_ground() -> void:
	var player: Player = spawn(A, Vector3(20.0, 0.0, 0.0))
	player.apply_look(Vector2(PI / 2.0, 0.0))
	player.push_remote_state(0.0, 0.0, Vector3(20.0, 0.0, 0.0), PI / 2.0, 0.0, 0)
	GameState.set_player_position(A, Vector3(20.0, 0.0, 0.0))
	await ticks(SEARCH_TICKS)
	give(A)
	ask(A, Carry.PUT_DOWN)
	var carry: StoryCarry = Story.get_carry(&"lid.a")
	assert_eq(carry.peer_id, 0)
	var yaw: float = player.get_yaw()
	var ahead: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, yaw)
	var expected: Vector3 = Vector3(20.0, 0.0, 0.0) + ahead * judge.settings.put_down_distance
	assert_almost_eq(carry.world_position, expected, Vector3.ONE * 0.02)
	assert_almost_eq(carry.yaw, yaw, 0.001)


func test_a_wall_ahead_keeps_the_lid_on_this_side() -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(6.0, 4.0, 0.4)
	wall.add_child(shape)
	wall.position = Vector3(30.0, 0.0, -0.9)
	add_child_autofree(wall)
	GameState.set_player_position(A, Vector3(30.0, 0.0, 0.0))
	await ticks(SEARCH_TICKS)
	give(A)
	ask(A, Carry.PUT_DOWN)
	var at: Vector3 = Story.get_carry(&"lid.a").world_position
	assert_between(at.z, -0.7 + judge.settings.put_down_room - 0.02, 0.0)


func test_nobody_puts_down_what_they_do_not_carry_or_while_down() -> void:
	give(A)
	ask(B, Carry.PUT_DOWN)
	assert_eq(Story.carried_by(A), &"lid.a")
	put_down(B)
	give(B, &"lid.b")
	ask(B, Carry.PUT_DOWN)
	assert_eq(Story.carried_by(B), &"lid.b")


func test_a_carrier_who_revives_puts_the_lid_down_first() -> void:
	put_down(B)
	give(A)
	health._take_revive_request(A, B, true)
	assert_eq(health.revive_target_of(A), B)
	assert_eq(Story.carried_by(A), &"")


func test_letting_go_as_the_scene_goes_is_not_judged() -> void:
	ask(A, LID)
	remove_child(yard)
	ask(A, LID, false)
	assert_eq(holders(LID), PackedInt32Array([A]), "Whoever takes the scene away forgets it")
	EventBus.player_left.emit(A)
	assert_eq(holders(LID), PackedInt32Array(), "Story sees to those who leave")
	add_child(yard)


func test_nothing_is_judged_in_free_roam() -> void:
	end_story()
	ask(A, LID)
	judge.review(now())
	assert_null(Story.get_hold(LID))
