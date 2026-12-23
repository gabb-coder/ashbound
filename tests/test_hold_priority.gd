extends HandsCase
## What one press of E does for the local player, on the real player scene: a
## friend before a thing, and never two things with one press.

const TAKE: StringName = &"take.lid.a"
## Longer than a tap and than any hold of HoldYard's takes to finish, ticks.
const LONG: int = 60
const TAP: int = 3

var me: Player
var targets: Array[StringName] = []
## What was asked of the host: [id, holding].
var asked: Array[Array] = []


func before_each() -> void:
	super()
	targets.clear()
	asked.clear()
	EventBus.local_hold_target_changed.connect(_on_target_changed)
	Story.hold_requested.connect(_on_hold_requested)
	me = await spawn_local()


func after_each() -> void:
	EventBus.local_hold_target_changed.disconnect(_on_target_changed)
	Story.hold_requested.disconnect(_on_hold_requested)
	super()


func _on_target_changed(id: StringName) -> void:
	targets.append(id)


func _on_hold_requested(_peer_id: int, id: StringName, holding: bool) -> void:
	asked.append([id, holding])


## Looks down at things on the ground ahead.
func _look_ahead() -> void:
	me.apply_look(Vector2(0.0, 0.5))


func test_the_thing_ahead_is_found_and_taken() -> void:
	assert_eq(me.get_hands_link().get_target(), TAKE)
	press()
	await ticks(3)
	assert_eq(holders(TAKE), PackedInt32Array([LOCAL]))
	assert_false(me.get_hands_link().allows_weapon())
	await ticks(LONG)
	assert_eq(Story.carried_by(LOCAL), &"lid.a")
	assert_eq(asked, [[TAKE, true]])


func test_not_what_is_behind_or_too_far() -> void:
	me.apply_look(Vector2(PI, 0.0))
	await ticks(3)
	assert_eq(me.get_hands_link().get_target(), &"")
	me.apply_look(Vector2(PI, 0.0))
	await ticks(3)
	assert_eq(me.get_hands_link().get_target(), TAKE)
	me.place(Vector3(0.0, 0.0, 6.0))
	await ticks(3)
	assert_eq(me.get_hands_link().get_target(), &"")
	assert_eq(targets, [TAKE, &"", TAKE, &""])


func test_the_nearest_to_the_middle_of_the_view_is_found() -> void:
	yard.get_thing(&"take.lid.b").position = Vector3(1.4, 0.5, -1.0)
	await ticks(3)
	assert_eq(me.get_hands_link().get_target(), TAKE)
	me.apply_look(Vector2(PI / 4.0, 0.0))
	await ticks(3)
	assert_eq(me.get_hands_link().get_target(), &"take.lid.b")


func test_what_is_held_stays_held_wherever_one_looks() -> void:
	press()
	await ticks(3)
	me.apply_look(Vector2(PI, 0.0))
	await ticks(3)
	assert_eq(holders(TAKE), PackedInt32Array([LOCAL]))


func test_letting_go_stops_it() -> void:
	press()
	await ticks(20)
	release()
	await ticks(LONG)
	assert_eq(asked, [[TAKE, true], [TAKE, false]])
	assert_eq(Story.carried_by(LOCAL), &"")


func test_a_friend_comes_before_a_thing() -> void:
	downed_teammate_near(me, Vector3(0.5, 0.0, -1.0))
	await ticks(SEARCH_TICKS)
	assert_eq(me.get_hands_link().get_target(), &"", "No prompt for the thing")
	press()
	await ticks(LONG)
	assert_eq(asked, [], "Never asked for")
	assert_eq(health.revive_target_of(LOCAL), TEAMMATE)


func test_the_press_that_revived_does_not_go_on_to_a_thing() -> void:
	downed_teammate_near(me, Vector3(0.5, 0.0, -1.0))
	await ticks(SEARCH_TICKS)
	press()
	await ticks(5)
	health._set_player_condition(TEAMMATE, ALIVE, 30.0, 0.0)
	await ticks(LONG)
	assert_eq(me.get_hands_link().get_target(), TAKE)
	assert_eq(asked, [])
	release()
	await ticks(2)
	press()
	await ticks(2)
	assert_eq(asked, [[TAKE, true]])


func test_a_friend_who_falls_beside_a_thing_takes_over() -> void:
	press()
	await ticks(3)
	downed_teammate_near(me, Vector3(0.5, 0.0, -1.0))
	await ticks(SEARCH_TICKS + 2)
	assert_eq(holders(TAKE), PackedInt32Array())
	assert_eq(asked, [[TAKE, true], [TAKE, false]])


func test_taking_a_lid_does_not_put_it_down_again() -> void:
	press()
	await ticks(LONG * 2)
	assert_eq(Story.carried_by(LOCAL), &"lid.a")
	release()
	await ticks(LONG)
	assert_eq(Story.carried_by(LOCAL), &"lid.a", "Nor does letting go")
	press()
	await ticks(TAP)
	assert_eq(Story.carried_by(LOCAL), &"", "The next press does")


func test_putting_down_does_not_take_it_up_again() -> void:
	give(LOCAL)
	await ticks(2)
	press()
	await ticks(LONG * 2)
	assert_eq(Story.carried_by(LOCAL), &"")
	assert_eq(asked, [[Carry.PUT_DOWN, true]])


func test_near_a_vent_a_hold_sets_and_a_tap_puts_down() -> void:
	me.place(HoldYard.VENT_AT + Vector3(0.0, 0.0, 1.2))
	_look_ahead()
	give(LOCAL)
	await ticks(SETTLE_TICKS)
	assert_eq(me.get_hands_link().get_target(), &"set.vent.two")
	press()
	await ticks(TAP)
	assert_eq(holders(&"set.vent.two"), PackedInt32Array([LOCAL]))
	release()
	await ticks(TAP)
	assert_eq(Story.carried_by(LOCAL), &"", "A tap")
	give(LOCAL)
	await ticks(TAP)
	press()
	await ticks(22)
	release()
	await ticks(TAP)
	assert_eq(Story.carried_by(LOCAL), &"lid.a", "Given up, not a tap")
	press()
	await ticks(LONG)
	assert_eq(Story.state.flag(HoldYard.VENT), StoryState.LID_SET)
	assert_eq(asked.back(), [&"set.vent.two", true], "And not straight on to packing")


func test_a_thing_with_no_room_is_not_offered() -> void:
	add_teammate(TEAMMATE, Vector3.ZERO)
	ask(TEAMMATE, TAKE)
	await ticks(2)
	assert_eq(me.get_hands_link().get_target(), &"")


func test_the_host_that_did_not_hear_is_asked_again() -> void:
	yard.judge._wanted.clear()
	yard.judge.set_physics_process(false)
	yard.get_thing(TAKE).is_open_to = func(_peer_id: int) -> bool: return true
	press()
	await ticks(2)
	yard.judge._wanted.clear()
	yard.judge.review(now())
	assert_eq(holders(TAKE), PackedInt32Array())
	await ticks(roundi(yard.judge.settings.ask_again_seconds * TICKS_PER_SECOND) + 2)
	assert_eq(asked, [[TAKE, true], [TAKE, true]])
	assert_eq(holders(TAKE), PackedInt32Array([LOCAL]))


func test_the_host_that_did_not_hear_them_let_go_is_told_again() -> void:
	Story.set_hold(TAKE, [LOCAL], now(), now() + 5.0, false)
	assert_eq(asked, [[TAKE, false]])


func test_nothing_to_hold_in_free_roam_or_while_down() -> void:
	put_down(LOCAL)
	await ticks(3)
	assert_eq(me.get_hands_link().get_target(), &"")
	health.reset()
	await ticks(3)
	assert_eq(me.get_hands_link().get_target(), TAKE)
	end_story()
	assert_eq(me.get_hands_link().get_target(), &"")
	press()
	await ticks(LONG)
	assert_eq(asked, [])
	assert_true(me.get_hands_link().allows_weapon())
