extends ClientCopyCase
## The story crossing a real ENet connection inside this process: what a
## client copy (tests/support/client_copy_case.gd) is told as it joins, how
## it gets over a lost change, and that it can change nothing. Leaving, and
## going on without the host: tests/manual/story_net_smoke.sh.

const STORY_PORT: int = 47822
const StoryScript: GDScript = preload("res://src/autoload/story.gd")
## Long enough for a reliable message to cross loopback and back, frames.
const DELIVERY_FRAMES: int = 10

var _guest: Node
var _guest_messages: StoryMessages
var _asked: Array[Array] = []


func _port() -> int:
	return STORY_PORT


func before_each() -> void:
	_asked.clear()
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")
	Story.change({&"step": &"lid_two", &"vent.two": StoryState.LID_SET, &"stone.at": 5.0})
	Story.set_carry(&"lid_one", HOST, MOVER_AT, 0.4)
	Story.set_hold(&"vent.two", [HOST], 3.0, 9.0, false)
	Story.play_line(&"early", 1.0)
	Story.play_line(&"late", 2.0)
	Story.hold_requested.connect(_note_hold_request)
	await super()
	_guest = _client_root.get_node("Story")
	_guest_messages = _guest.get_node("Messages")
	await wait_process_frames(DELIVERY_FRAMES)


func after_each() -> void:
	Story.hold_requested.disconnect(_note_hold_request)
	super()
	GameState.reset()
	Story._messages.live.forget()
	Story._messages.lines.forget()
	Story.state = StoryState.new()
	GameState.world_kind = GameState.WorldKind.FREE
	NetManager.clock.reset()


func _add_client_systems(combat: StubCombat) -> void:
	var story: Node = StoryScript.new()
	story.name = "Story"
	combat.get_parent().add_child(story)


func test_a_newcomer_is_told_everything() -> void:
	assert_false(_guest.is_host())
	assert_eq(_guest.state.revision, Story.state.revision)
	assert_eq(_guest.state.values, Story.state.values)
	assert_eq(_guest.carried_by(HOST), &"lid_one")
	assert_eq(_guest.get_carry(&"lid_one").world_position, MOVER_AT)
	assert_eq(_guest.get_hold(&"vent.two").peer_ids, PackedInt32Array([HOST]))
	assert_eq(_guest.get_hold(&"vent.two").ends_at, 9.0)


## A line is placed by the host's clock, so it waits for that. What was said
## before is known at once.
func test_a_newcomers_line_waits_for_the_clock() -> void:
	assert_eq(_guest.lines_played, [&"early", &"late"] as Array[StringName])
	watch_signals(EventBus)
	_guest_messages.lines.forget()
	Story._messages._play_line.rpc_id(_client_id(), &"soon", 30.0)
	await wait_process_frames(DELIVERY_FRAMES)
	assert_signal_not_emitted(EventBus, "story_line_started")
	assert_eq(_guest.lines_played, [] as Array[StringName])
	_sync_client_clock()
	await wait_process_frames(DELIVERY_FRAMES)
	assert_signal_emitted_with_parameters(EventBus, "story_line_started", [&"soon", 30.0])
	assert_eq(_guest.lines_played, [&"soon"] as Array[StringName])


func test_every_change_reaches_a_guest() -> void:
	Story.change({&"vent.two": StoryState.LID_LIDDED, &"vent.two.packed": 1.0})
	Story.set_carry(&"lid_one", 0, Vector3.ONE, 1.0)
	Story.set_hold(&"vent.two", [HOST], 3.0, 9.0, true)
	await wait_process_frames(DELIVERY_FRAMES)
	assert_eq(_guest.state.flag(&"vent.two"), StoryState.LID_LIDDED)
	assert_eq(_guest.state.revision, Story.state.revision)
	assert_eq(_guest.get_carry(&"lid_one").world_position, Vector3.ONE)
	assert_null(_guest.get_hold(&"vent.two"))


## The host changes something the guest never hears of; the next change
## shows it the gap, and it is sent everything.
func test_a_lost_change_is_made_good() -> void:
	_lose_a_change()
	_guest_messages.live.take_hold(&"vent.five", [HOST], 0.0, 1.0, false)
	Story._messages._sent_at.clear()
	Story.change({&"vent.five": StoryState.LID_SET})
	await wait_process_frames(DELIVERY_FRAMES)
	assert_eq(_guest.state.values, Story.state.values)
	assert_eq(_guest.state.revision, Story.state.revision)
	assert_null(_guest.get_hold(&"vent.five"), "a hold whose end was lost ends too")
	assert_not_null(_guest.get_hold(&"vent.two"))


## Refused for asking too soon, a guest asks again until it is answered, but
## not every frame.
func test_a_guest_asks_again_and_not_too_often() -> void:
	_lose_a_change()
	Story._messages.catch_up_interval = 0.4
	_guest_messages.catch_up_interval = 0.1
	Story._messages._sent_at[_client_id()] = NetManager.local_time()
	Story.change({&"vent.five": StoryState.LID_SET})
	await wait_process_frames(DELIVERY_FRAMES)
	assert_eq(_guest.state.flag(&"vent.five"), StoryState.LID_OPEN, "asked too soon")
	assert_gt(_guest_messages._ask_in, 0.0)
	await wait_seconds(0.7)
	Story._messages.catch_up_interval = 1.0
	assert_eq(_guest.state.values, Story.state.values)


## Should the host's word never come, a guest asks for it.
func test_a_guest_that_is_told_nothing_asks() -> void:
	Story._messages._sent_at.clear()
	_guest_messages.first_wait = 0.1
	_guest_messages.expect_host()
	assert_false(_guest_messages.is_caught_up)
	await wait_seconds(0.4)
	assert_true(_guest_messages.is_caught_up)


func test_a_repeated_change_does_no_harm() -> void:
	var before: Dictionary = _guest.state.values.duplicate()
	Story._messages._apply_changes.rpc_id(_client_id(), Story.state.revision, {&"step": &"peg"})
	await wait_process_frames(DELIVERY_FRAMES)
	assert_eq(_guest.state.values, before)
	assert_false(_guest_messages._wants_catch_up)


func test_a_guest_can_change_nothing() -> void:
	var values: Dictionary = Story.state.values.duplicate()
	var own: Dictionary = _guest.state.values.duplicate()
	_guest.change({&"step": &"peg"})
	_guest.play_line(&"mine", 0.0)
	_guest.set_hold(&"vent.six", [_client_id()], 0.0, 1.0, false)
	_guest.set_carry(&"lid_two", _client_id(), Vector3.ZERO, 0.0)
	await wait_process_frames(DELIVERY_FRAMES)
	assert_eq(_guest.state.values, own)
	assert_eq(Story.state.values, values)
	assert_null(Story.get_hold(&"vent.six"))
	assert_null(Story.get_carry(&"lid_two"))
	assert_false(Story.lines_played.has(&"mine"))


## What only the host may send, sent by a guest, never runs on the host. The
## engine turns it down by the mode each message declares.
func test_only_the_host_may_send_what_is_so() -> void:
	var config: Dictionary = (StoryMessages as Script).get_rpc_config()
	for message: StringName in [
		&"_apply_changes", &"_play_line", &"_set_hold", &"_set_carry", &"_catch_up",
	]:
		assert_eq(
			config[message]["rpc_mode"], MultiplayerAPI.RPC_MODE_AUTHORITY, String(message)
		)
		assert_eq(
			config[message]["transfer_mode"], MultiplayerPeer.TRANSFER_MODE_RELIABLE
		)
	assert_eq(_guest_messages.get_multiplayer_authority(), HOST)


func test_a_guests_hold_request_is_heard_by_the_host() -> void:
	_guest.request_hold(&"vent.six", true)
	await wait_process_frames(DELIVERY_FRAMES)
	assert_eq(_asked, [[_client_id(), &"vent.six", true]])


## In free roam a joining player hears nothing of any story.
func test_no_story_is_sent_in_free_roam() -> void:
	GameState.world_kind = GameState.WorldKind.FREE
	var other: Node = await _join("ClientPeerTwo")
	await wait_process_frames(DELIVERY_FRAMES)
	assert_eq(other.get_node("Story").state.values.size(), 0)
	assert_false(other.get_node("Story/Messages").is_caught_up)


## A change on the host that no peer is told of.
func _lose_a_change() -> void:
	Story.state.apply({&"peg": &"down"})
	Story.state.revision += 1


func _note_hold_request(peer_id: int, id: StringName, holding: bool) -> void:
	_asked.append([peer_id, id, holding])
