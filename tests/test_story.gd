extends GutTest
## /root/Story on its own: what the host may do, what it refuses, and what
## goes when someone leaves or falls. Between peers: test_story_net.gd.

const TEST_PORT: int = 47821
const GUEST: int = 5
const OTHER_GUEST: int = 6
const STOOD_AT: Vector3 = Vector3(12.0, 0.0, -7.0)

var _asked: Array[Array] = []


func before_each() -> void:
	_asked.clear()
	WorldOrigin.reset()
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")
	Story.hold_requested.connect(_note_hold_request)


func after_each() -> void:
	Story.hold_requested.disconnect(_note_hold_request)
	NetManager.leave_game()
	GameState.reset()
	GameState.clear_player_positions()
	Story._messages.live.forget()
	Story._messages.lines.forget()
	Story.state = StoryState.new()
	GameState.world_kind = GameState.WorldKind.FREE


func test_offline_this_peer_decides_the_story() -> void:
	assert_true(Story.is_host())
	assert_true(Story.is_active())
	GameState.world_kind = GameState.WorldKind.FREE
	assert_false(Story.is_active())


func test_a_change_counts_one_revision_and_leaves_out_what_is_so() -> void:
	watch_signals(EventBus)
	Story.change({&"vent.two": StoryState.LID_SET, &"vent.five": StoryState.LID_OPEN})
	assert_eq(Story.state.revision, 1)
	assert_eq(Story.state.flag(&"vent.two"), StoryState.LID_SET)
	assert_signal_emit_count(EventBus, "story_changed", 1)
	assert_signal_emitted_with_parameters(
		EventBus, "story_changed", [&"vent.two", StoryState.LID_SET]
	)
	Story.change({&"vent.two": StoryState.LID_SET})
	assert_eq(Story.state.revision, 1, "nothing came to pass")
	assert_signal_not_emitted(EventBus, "story_step_changed")


func test_a_step_is_told_after_what_changed_with_it() -> void:
	var told: Array = []
	var note_change: Callable = func(key: StringName, _value: Variant) -> void: told.append(key)
	var note_step: Callable = func(chapter: StringName, step: StringName) -> void:
		told.append([chapter, step])
	EventBus.story_changed.connect(note_change)
	EventBus.story_step_changed.connect(note_step)
	Story.change({&"step": &"lid_two", &"vent.two": StoryState.LID_SET})
	EventBus.story_changed.disconnect(note_change)
	EventBus.story_step_changed.disconnect(note_step)
	assert_eq(told, [&"step", &"vent.two", [&"ch1", &"lid_two"]])


## A listener may change the story on hearing of a change. The last word told
## of each key must be how it stands.
func test_a_change_made_on_hearing_of_one_is_not_told_backwards() -> void:
	var told: Array = []
	var listener: Callable = func(key: StringName, value: Variant) -> void:
		if key == &"first":
			Story.change({&"second": 2})
		told.append([key, value])
	EventBus.story_changed.connect(listener)
	Story.change({&"first": 1, &"second": 1})
	EventBus.story_changed.disconnect(listener)
	assert_eq(told, [[&"second", 2], [&"first", 1]])
	assert_eq(Story.state.revision, 2)


func test_junk_changes_nothing() -> void:
	Story.change({&"vent.two": &"gone"})
	assert_eq(Story.state.revision, 0)


func test_nothing_is_written_in_free_roam() -> void:
	GameState.world_kind = GameState.WorldKind.FREE
	watch_signals(EventBus)
	Story.change({&"step": &"peg"})
	Story.play_line(&"line", 0.0)
	Story.set_hold(&"vent.two", [1], 0.0, 1.0, false)
	Story.set_carry(&"lid_one", 1, Vector3.ZERO, 0.0)
	Story.request_hold(&"vent.two", true)
	assert_eq(Story.state.revision, 0)
	assert_eq(Story.lines_played, [] as Array[StringName])
	assert_null(Story.get_hold(&"vent.two"))
	assert_null(Story.get_carry(&"lid_one"))
	assert_eq(_asked, [])
	assert_signal_not_emitted(EventBus, "story_changed")


func test_lines_are_kept_once_each_in_order() -> void:
	watch_signals(EventBus)
	Story.play_line(&"one", 3.0)
	Story.play_line(&"two", 5.0)
	Story.play_line(&"one", 9.0)
	assert_eq(Story.lines_played, [&"one", &"two"] as Array[StringName])
	assert_signal_emit_count(EventBus, "story_line_started", 3)
	assert_signal_emitted_with_parameters(EventBus, "story_line_started", [&"one", 9.0])


func test_a_hold_is_there_until_it_ends() -> void:
	watch_signals(EventBus)
	Story.set_hold(&"vent.two", [1, GUEST], 10.0, 16.0, false)
	var hold: StoryHold = Story.get_hold(&"vent.two")
	assert_eq(hold.peer_ids, PackedInt32Array([1, GUEST]))
	assert_eq([hold.started_at, hold.ends_at], [10.0, 16.0])
	Story.set_hold(&"vent.two", [1, GUEST], 10.0, 16.0, true)
	assert_null(Story.get_hold(&"vent.two"))
	assert_signal_emitted_with_parameters(
		EventBus, "story_hold_changed",
		[&"vent.two", PackedInt32Array([1, GUEST]), 10.0, 16.0, true]
	)


func test_a_lid_is_with_its_carrier_or_where_it_lies() -> void:
	Story.set_carry(&"lid_one", GUEST, Vector3.ZERO, 0.0)
	assert_eq(Story.carried_by(GUEST), &"lid_one")
	assert_eq(Story.carried_by(1), &"")
	Story.set_carry(&"lid_one", 0, STOOD_AT, 1.5)
	assert_eq(Story.carried_by(GUEST), &"")
	assert_eq(Story.carried_by(0), &"", "lying on the ground is with nobody")
	assert_eq(Story.get_carry(&"lid_one").world_position, STOOD_AT)
	assert_eq(Story.get_carry(&"lid_one").yaw, 1.5)


func test_the_hosts_own_hold_needs_no_message() -> void:
	Story.request_hold(&"vent.two", true)
	Story.request_hold(&"vent.two", false)
	assert_eq(_asked, [[1, &"vent.two", true], [1, &"vent.two", false]])


func test_junk_from_a_client_is_not_heard() -> void:
	var messages: StoryMessages = Story._messages
	messages._take_hold_request(GUEST, &"vent.two", true)
	assert_eq(_asked, [], "from nobody in the session")
	GameState.add_player(GUEST)
	messages._take_hold_request(GUEST, &"", true)
	messages._take_hold_request(GUEST, StringName("x".repeat(5000)), true)
	assert_eq(_asked, [])
	messages._take_hold_request(GUEST, &"vent.two", true)
	assert_eq(_asked, [[GUEST, &"vent.two", true]])


func test_a_flood_of_requests_is_cut_short_but_letting_go_is_heard() -> void:
	GameState.add_player(GUEST)
	GameState.add_player(OTHER_GUEST)
	Story.set_hold(&"vent.two", [GUEST], 0.0, 10.0, false)
	for time: int in 200:
		Story._messages._take_hold_request(GUEST, &"vent.five", true)
	assert_lt(_asked.size(), 10)
	_asked.clear()
	Story._messages._take_hold_request(GUEST, &"vent.two", false)
	assert_eq(_asked, [[GUEST, &"vent.two", false]])
	Story._messages._take_hold_request(OTHER_GUEST, &"vent.two", true)
	assert_eq(_asked.size(), 2, "one player's flood is not another's")


func test_who_leaves_lets_go_of_everything() -> void:
	_start_session_with_guest()
	Story.set_carry(&"lid_one", GUEST, Vector3.ZERO, 0.7)
	Story.set_hold(&"vent.two", [1, GUEST], 10.0, 16.0, false)
	Story.set_hold(&"vent.six", [GUEST], 11.0, 23.0, false)
	GameState.remove_player(GUEST)
	assert_eq(Story.carried_by(GUEST), &"")
	assert_eq(Story.get_carry(&"lid_one").world_position, STOOD_AT)
	assert_almost_eq(Story.get_carry(&"lid_one").yaw, 0.7, 0.001)
	assert_eq(Story.get_hold(&"vent.two").peer_ids, PackedInt32Array([1]))
	assert_null(Story.get_hold(&"vent.six"), "nobody is left at it")
	assert_eq(_asked, [[GUEST, &"vent.two", false], [GUEST, &"vent.six", false]])


func test_who_falls_lets_go_of_everything() -> void:
	_start_session_with_guest()
	Story.set_carry(&"lid_one", GUEST, Vector3.ZERO, 0.0)
	Story.set_carry(&"lid_two", 1, Vector3.ZERO, 0.0)
	Story.set_hold(&"vent.two", [GUEST], 10.0, 16.0, false)
	EventBus.player_downed.emit(GUEST)
	assert_eq(Story.get_carry(&"lid_one").peer_id, 0)
	assert_eq(Story.get_carry(&"lid_one").world_position, STOOD_AT)
	assert_null(Story.get_hold(&"vent.two"))
	assert_eq(Story.carried_by(1), &"lid_two", "whoever stands keeps theirs")


## Whoever judges holds may answer a leaver with times of its own.
func test_the_judges_own_answer_to_a_leaver_stands() -> void:
	_start_session_with_guest()
	Story.set_hold(&"vent.two", [1, GUEST], 10.0, 16.0, false)
	var judge: Callable = func(peer_id: int, id: StringName, holding: bool) -> void:
		if peer_id == GUEST and not holding:
			Story.set_hold(id, [1], 12.0, 20.0, false)
	Story.hold_requested.connect(judge)
	GameState.remove_player(GUEST)
	Story.hold_requested.disconnect(judge)
	assert_eq(Story.get_hold(&"vent.two").peer_ids, PackedInt32Array([1]))
	assert_eq(Story.get_hold(&"vent.two").ends_at, 20.0)


## In a jump, or over a ledge: the lid lies on the ground below.
func test_a_dropped_lid_lies_on_the_ground() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(4.0, 1.0, 4.0)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.collision_layer = PhysicsLayers.WORLD
	add_child_autofree(floor_body)
	floor_body.global_position = STOOD_AT + Vector3.DOWN * 3.5
	await wait_physics_frames(2)
	_start_session_with_guest()
	Story.set_carry(&"lid_one", GUEST, Vector3.ZERO, 0.0)
	EventBus.player_downed.emit(GUEST)
	var lies_at: Vector3 = Story.get_carry(&"lid_one").world_position
	assert_almost_eq(lies_at, STOOD_AT + Vector3.DOWN * 3.0, Vector3.ONE * 0.01)


func test_the_hosts_session_ending_ends_every_hold_and_carry() -> void:
	_start_session_with_guest()
	GameState.set_player_position(1, Vector3.ONE)
	Story.change({&"step": &"lid_two"})
	Story.set_carry(&"lid_one", GUEST, Vector3.ZERO, 0.0)
	Story.set_carry(&"lid_two", 1, Vector3.ZERO, 0.0)
	Story.set_hold(&"vent.two", [1, GUEST], 10.0, 16.0, false)
	NetManager.leave_game()
	assert_null(Story.get_hold(&"vent.two"))
	assert_eq([Story.carried_by(1), Story.carried_by(GUEST)], [&"", &""])
	assert_eq(Story.state.flag(&"step"), &"lid_two", "the story itself goes on")
	assert_false(Story.host_left_card)


func test_an_attempt_to_join_that_fails_changes_nothing() -> void:
	Story.set_carry(&"lid_one", 1, Vector3.ZERO, 0.0)
	Story.change({&"stone.at": 4.0, &"vent.two": StoryState.LID_SET})
	Story.play_line(&"own", 1.0)
	NetManager.join_game("127.0.0.1", TEST_PORT)
	Story.change({&"step": &"peg"})
	assert_eq(Story.state.flag(&"step"), &"walk_in", "nobody decides while connecting")
	NetManager.end_session(NetManager.END_CONNECTION_FAILED)
	assert_eq(Story.carried_by(1), &"lid_one")
	assert_eq(Story.lines_played, [&"own"] as Array[StringName])
	assert_eq(Story.state.get_value(&"stone.at"), 4.0)
	assert_eq(Story.state.flag(&"vent.two"), StoryState.LID_SET)
	assert_true(Story.is_active())


## The host's story is another version: the join ends, and this peer is where
## it was. Its own story, if it had one, was never touched.
func test_another_versions_story_ends_the_join() -> void:
	GameState.world_kind = GameState.WorldKind.FREE
	Story.state = StoryState.new()
	var theirs: StoryState = StoryState.new_story(&"ch1")
	watch_signals(EventBus)
	_join_a_story(theirs, StoryState.CONTENT_VERSION + 1)
	assert_true(Story.is_active())
	await wait_process_frames(2)
	assert_signal_emitted_with_parameters(
		EventBus, "session_ended", [NetManager.END_OTHER_VERSION]
	)
	assert_false(NetManager.is_online())
	assert_false(Story.is_active(), "back in free roam")
	assert_eq(Story.state.values.size(), 0)
	assert_false(Story.host_left_card)


func test_a_story_that_cannot_be_read_ends_the_join_too() -> void:
	watch_signals(EventBus)
	var theirs: StoryState = StoryState.new_story(&"ch1")
	theirs.values[&"vent.two"] = &"gone"
	Story.play_line(&"own", 1.0)
	_join_a_story(theirs, StoryState.CONTENT_VERSION, ["theirs"])
	await wait_process_frames(2)
	assert_signal_emitted_with_parameters(
		EventBus, "session_ended", [NetManager.END_OTHER_VERSION]
	)
	assert_true(Story.is_active(), "this peer had a story of its own")
	assert_eq(Story.lines_played, [&"own"] as Array[StringName])
	assert_eq(Story.state.flag(&"vent.two"), StoryState.LID_OPEN)


func test_a_guest_with_a_story_of_its_own_takes_the_hosts_whole() -> void:
	Story.change({&"cue.clang": true, &"vent.six": StoryState.LID_LIDDED})
	Story.set_carry(&"lid_one", 1, Vector3.ZERO, 0.0)
	Story.play_line(&"own", 1.0)
	Story.play_line(&"shared", 2.0)
	var theirs: StoryState = StoryState.new_story(&"ch1")
	theirs.apply({&"step": &"lid_five"})
	theirs.revision = 40
	watch_signals(EventBus)
	_join_a_story(theirs, StoryState.CONTENT_VERSION, ["theirs", "shared"])
	assert_eq(Story.lines_played, [&"theirs", &"shared"] as Array[StringName])
	assert_eq(Story._messages.lines.last_id, &"", "its own last line is no longer the last")
	assert_eq(Story.state.values, theirs.values)
	assert_eq(Story.state.revision, 40)
	assert_eq(Story.carried_by(1), &"", "player 1 is the host now")
	assert_signal_emitted_with_parameters(EventBus, "story_changed", [&"cue.clang", null])
	assert_signal_emitted_with_parameters(EventBus, "story_step_changed", [&"ch1", &"lid_five"])
	NetManager.leave_game()


## Caught up again in the middle of a session: the host's list stands, a line
## that has begun does not begin again, and one that waits still will.
func test_a_guest_caught_up_again_starts_no_line_twice() -> void:
	var theirs: StoryState = StoryState.new_story(&"ch1")
	_join_a_story(theirs, StoryState.CONTENT_VERSION)
	var now: float = NetManager.local_time()
	watch_signals(EventBus)
	Story._messages._take_line(&"one", 3.0)
	assert_signal_not_emitted(EventBus, "story_line_started", "the host's clock is not known")
	_catch_up(theirs, StoryState.CONTENT_VERSION, ["missed", "one"])
	NetManager.clock.add_answer(now, now, now)
	Story._messages._start_lines()
	assert_signal_emit_count(EventBus, "story_line_started", 1, "it waited through that")
	_catch_up(theirs, StoryState.CONTENT_VERSION, ["missed", "one"])
	Story._messages._take_line(&"one", 3.0)
	assert_signal_emit_count(EventBus, "story_line_started", 1)
	assert_eq(Story.lines_played, [&"missed", &"one"] as Array[StringName])
	NetManager.leave_game()


## What reaches a guest before the host's whole story says nothing of what
## it is a change to.
func test_a_guest_hears_nothing_before_it_is_told_everything() -> void:
	Story.change({&"step": &"lid_two"})
	var before: Dictionary = Story.state.values.duplicate()
	assert_eq(NetManager.join_game("127.0.0.1", TEST_PORT), OK)
	EventBus.session_started.emit()
	NetManager._take_world_seed(GameState.ground_seed, GameState.WorldKind.STORY)
	watch_signals(EventBus)
	Story._messages._take_changes(Story.state.revision + 1, {&"step": &"peg"})
	Story._messages._take_carry(&"lid_one", 1, STOOD_AT, 0.0)
	Story._messages.live.take_hold(&"vent.two", [1], 0.0, 9.0, false)
	Story._messages._take_line(&"early", 1.0)
	assert_eq(Story.state.values, before)
	assert_eq(Story.state.revision, 1)
	assert_null(Story.get_carry(&"lid_one"))
	assert_null(Story.get_hold(&"vent.two"))
	assert_eq(Story._messages.lines.last_id, &"")
	assert_signal_not_emitted(EventBus, "story_changed")
	NetManager.leave_game()


func test_starting_is_refused_online_and_without_a_main_scene() -> void:
	assert_false(Story.start_story(), "there is no Main here to replace")
	var main: Node = Node.new()
	main.add_to_group(StoryLauncher.MAIN_GROUP)
	add_child_autofree(main)
	var earlier: StoryState = StoryState.new_story(&"ch1")
	assert_eq(NetManager.host_game(TEST_PORT), OK)
	assert_false(Story.start_story())
	assert_false(Story.continue_from(earlier))
	assert_false(Story.start_free_roam())
	NetManager.leave_game()
	NetManager.join_game("127.0.0.1", TEST_PORT)
	assert_false(Story.start_story(), "nor while still connecting")
	NetManager.leave_game()
	earlier.content_version = StoryState.CONTENT_VERSION + 1
	assert_false(Story.continue_from(earlier), "nor from another version's state")
	assert_false(Story.continue_from(null))
	await wait_process_frames(2)
	assert_true(is_instance_valid(main) and main.is_inside_tree())


## This peer joins a session whose host tells it `theirs`, as far as it can
## tell without there being one: it goes on connecting all the while.
func _join_a_story(theirs: StoryState, version: int, said: PackedStringArray = []) -> void:
	assert_eq(NetManager.join_game("127.0.0.1", TEST_PORT), OK)
	EventBus.session_started.emit()
	NetManager._take_world_seed(GameState.ground_seed, GameState.WorldKind.STORY)
	_catch_up(theirs, version, said)


func _catch_up(theirs: StoryState, version: int, said: PackedStringArray) -> void:
	var snapshot: Dictionary = theirs.to_dictionary()
	snapshot["lines"] = said
	Story._messages._take_catch_up(snapshot, version)


## Hosts, and adds a guest by name only, standing at STOOD_AT.
func _start_session_with_guest() -> void:
	assert_eq(NetManager.host_game(TEST_PORT), OK)
	GameState.add_player(GUEST)
	GameState.set_player_position(GUEST, STOOD_AT)


func _note_hold_request(peer_id: int, id: StringName, holding: bool) -> void:
	_asked.append([peer_id, id, holding])
