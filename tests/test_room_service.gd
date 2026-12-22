extends RoomCase
## Rooms as the menu sees them, from asking for a code to leaving, with the
## real NetManager underneath.

const PEER_ID: int = 4711
const OTHER_CODE: String = "ZZZ999"

var _rooms: RoomService
var _page: FakeBrowserPage
## The states room_changed told of.
var _states: Array[int] = []


func before_each() -> void:
	super()
	_page = FakeBrowserPage.new()
	_rooms = RoomService.new()
	_rooms.settings = settings
	_rooms.page = _page
	_rooms.mailbox = mailbox
	_rooms.make_connection = make_connection
	add_child_autofree(_rooms)
	# The checks drive the time themselves.
	_rooms.set_process(false)
	_states.clear()
	EventBus.room_changed.connect(_on_room_changed)


func after_each() -> void:
	EventBus.room_changed.disconnect(_on_room_changed)
	super()


func _on_room_changed(state: int, _code: String) -> void:
	_states.append(state)


func _run_for(seconds: float, step: float = 0.1) -> void:
	for _i: int in ceili(seconds / step) + 1:
		_rooms._process(step)


func _open() -> void:
	_rooms.open_room()
	sends.answer(201, grant())


## The next pull brings `messages`.
func _deliver(messages: Array[Dictionary]) -> void:
	while not pulls.is_busy():
		_rooms._process(0.1)
	pulls.answer(200, {"messages": messages})


func _look_for_room() -> void:
	_rooms.join_room(CODE)
	_rooms._process(0.1)
	sends.answer(202, {"iceServers": ICE_SERVERS})


func _start_linking() -> void:
	_look_for_room()
	_deliver([listed("host", SignalKind.OFFER, offer(PEER_ID))])


func test_the_desktop_has_no_rooms() -> void:
	assert_false(NetManager.rooms.is_supported())
	assert_eq(NetManager.rooms.open_room(), ERR_UNAVAILABLE)
	assert_eq(NetManager.rooms.join_room(CODE), ERR_UNAVAILABLE)
	assert_eq(NetManager.rooms.state, RoomService.State.IDLE)


func test_hosting_starts_once_there_is_a_code() -> void:
	assert_eq(_rooms.open_room(), OK)
	assert_eq(sends.posts[0].body, {"op": "open"})
	assert_eq(_rooms.state, RoomService.State.OPENING)
	assert_false(NetManager.is_online(), "still playing solo")
	assert_true(_page.keeps_running)
	sends.answer(201, grant())
	assert_eq(_rooms.state, RoomService.State.OPEN)
	assert_eq(_rooms.code, CODE)
	assert_true(NetManager.is_online())
	assert_true(NetManager.is_host())
	assert_eq(_states, [RoomService.State.OPENING, RoomService.State.OPEN])
	_rooms._process(0.1)
	assert_eq(pulls.posts[0].body, {"op": "pull", "token": TOKEN, "ack": []})


func test_says_when_the_service_gives_no_code() -> void:
	_rooms.open_room()
	sends.answer(503)
	assert_eq(_rooms.state, RoomService.State.IDLE)
	assert_eq(_rooms.problem, RoomService.Problem.SERVICE_DOWN)
	assert_false(NetManager.is_online())
	assert_false(_page.keeps_running)
	assert_eq(_rooms.open_room(), OK)
	assert_eq(_rooms.problem, RoomService.Problem.NONE)


func test_one_room_at_a_time() -> void:
	_open()
	assert_eq(_rooms.open_room(), ERR_ALREADY_IN_USE)
	assert_eq(_rooms.join_room(OTHER_CODE), ERR_ALREADY_IN_USE)
	assert_eq(_rooms.reopen_room(), ERR_UNAVAILABLE)


func test_makes_newcomers_an_offer_and_acknowledges_them() -> void:
	_open()
	_deliver([listed(ANNA, SignalKind.HELLO, {"build": BUILD})])
	_run_for(settings.gather_seconds)
	var offers: Array[Dictionary] = sends.bodies("kind", SignalKind.OFFER)
	assert_eq(offers.size(), 1)
	assert_eq(offers[0].to, ANNA)
	assert_eq(offers[0].token, TOKEN)
	assert_eq((pulls.posts[1].body.ack as Array).size(), 1)


func test_hears_of_a_fifth_player_and_says_it_is_full() -> void:
	_open()
	for i: int in GameState.MAX_PLAYERS - 1:
		GameState.add_player(100 + i)
	_deliver([])
	_deliver([listed(ANNA, SignalKind.HELLO, {"build": BUILD})])
	assert_eq(farewells.posts[0].body.data, {"reason": SignalKind.REASON_FULL})


func test_tells_the_host_when_nobody_new_can_join() -> void:
	_open()
	_rooms._process(0.1)
	pulls.answer(503)
	_run_for(settings.trouble_seconds - 1.0)
	assert_false(_rooms.is_in_trouble, "a hiccup")
	_run_for(2.0)
	assert_true(_rooms.is_in_trouble)
	assert_eq(_states.size(), 3)
	_deliver([])
	_rooms._process(0.1)
	assert_false(_rooms.is_in_trouble)
	assert_eq(_states.size(), 4)
	assert_eq(_rooms.state, RoomService.State.OPEN)


func test_closes_when_nobody_joins_and_reopens_under_the_same_code() -> void:
	_open()
	_rooms._process(settings.close_seconds)
	assert_eq(_rooms.state, RoomService.State.CLOSED)
	assert_true(NetManager.is_online(), "the session goes on")
	assert_true(_page.keeps_running)
	var looks: int = pulls.posts.size()
	_run_for(20.0)
	assert_eq(pulls.posts.size(), looks, "it has stopped looking")
	assert_eq(_rooms.reopen_room(), OK)
	assert_eq(sends.posts[-1].body, {"op": "open", "token": TOKEN})
	sends.answer(200, grant(CODE, "newer"))
	assert_eq(_rooms.state, RoomService.State.OPEN)
	_rooms._process(0.1)
	assert_eq(pulls.posts[-1].body.token, "newer")


func test_reopens_under_a_new_code_when_the_old_one_has_run_out() -> void:
	_open()
	var world_seed: int = GameState.world_seed
	_rooms._process(settings.close_seconds)
	_rooms.reopen_room()
	sends.answer(401)
	assert_eq(sends.posts[-1].body, {"op": "open"})
	sends.answer(201, grant(OTHER_CODE))
	assert_eq(_rooms.state, RoomService.State.OPEN)
	assert_eq(_rooms.code, OTHER_CODE)
	assert_eq(GameState.world_seed, world_seed, "the same session")


func test_the_host_can_change_the_code_and_play_on() -> void:
	assert_eq(_rooms.change_code(), ERR_UNAVAILABLE)
	_open()
	GameState.add_player(100)
	var world_seed: int = GameState.world_seed
	_deliver([listed(ANNA, SignalKind.HELLO, {"build": BUILD})])
	assert_eq(_rooms.change_code(), OK)
	assert_eq(_rooms.state, RoomService.State.OPENING)
	assert_eq(farewells.posts[0].body.data, {"reason": SignalKind.REASON_CLOSED})
	assert_eq(_rooms.change_code(), ERR_UNAVAILABLE)
	assert_eq(sends.posts[-1].body, {"op": "open"}, "not the old one again")
	sends.answer(201, grant(OTHER_CODE, "other"))
	assert_eq(_rooms.state, RoomService.State.OPEN)
	assert_eq(_rooms.code, OTHER_CODE)
	assert_eq(GameState.world_seed, world_seed)
	assert_eq(GameState.player_count(), 2)
	_rooms._process(0.1)
	assert_eq(pulls.posts[-1].body.token, "other", "nobody listens for the old code")


func test_changing_the_code_can_fail_and_be_made_up_for() -> void:
	_open()
	_rooms.change_code()
	sends.answer(503)
	assert_eq(_rooms.state, RoomService.State.CLOSED)
	assert_eq(_rooms.problem, RoomService.Problem.SERVICE_DOWN)
	assert_true(NetManager.is_online())
	_rooms.reopen_room()
	assert_eq(sends.posts[-1].body, {"op": "open"})


func test_stays_closed_when_reopening_fails_or_is_cancelled() -> void:
	_open()
	_rooms._process(settings.close_seconds)
	_rooms.reopen_room()
	sends.answer(503)
	assert_eq(_rooms.state, RoomService.State.CLOSED)
	assert_eq(_rooms.problem, RoomService.Problem.SERVICE_DOWN)
	_rooms.reopen_room()
	_rooms.cancel()
	assert_eq(_rooms.state, RoomService.State.CLOSED)
	assert_false(sends.is_busy())
	assert_true(NetManager.is_online())


func test_a_host_alone_behind_a_hidden_page_closes_the_room() -> void:
	_open()
	GameState.add_player(100)
	_page.is_hidden_now = true
	_rooms._process(settings.hidden_alone_seconds)
	assert_eq(_rooms.state, RoomService.State.OPEN, "a friend is still here")
	GameState.remove_player(100)
	_rooms._process(settings.hidden_alone_seconds)
	assert_eq(_rooms.state, RoomService.State.CLOSED)


func test_renews_its_claim_and_gives_new_links_the_fresh_servers() -> void:
	_open()
	_rooms._process(settings.renew_seconds)
	assert_eq(sends.posts[-1].body, {"op": "open", "token": TOKEN})
	var renewed: Dictionary = grant(CODE, "newer")
	renewed["iceServers"] = [{"urls": ["turn:fresh"]}]
	sends.answer(200, renewed)
	assert_eq(_rooms.state, RoomService.State.OPEN)
	_deliver([listed(ANNA, SignalKind.HELLO, {"build": BUILD})])
	assert_eq(connections[0].configuration, {"iceServers": [{"urls": ["turn:fresh"]}]})


func test_a_lost_claim_closes_the_room() -> void:
	_open()
	_rooms._process(0.1)
	pulls.answer(401)
	assert_eq(_rooms.state, RoomService.State.CLOSED)


func test_leaving_the_session_ends_the_room() -> void:
	_open()
	_deliver([listed(ANNA, SignalKind.HELLO, {"build": BUILD})])
	NetManager.leave_game()
	assert_eq(_rooms.state, RoomService.State.IDLE)
	assert_eq(_states[-2], RoomService.State.OPEN, "it is not said to be closed first")
	assert_eq(farewells.posts[0].body.data, {"reason": SignalKind.REASON_CLOSED})
	assert_eq(farewells.posts[0].body.to, ANNA)
	assert_true(_page.keeps_running, "until that is sent")
	farewells.answer(202)
	assert_false(_page.keeps_running)
	assert_eq(_rooms.open_room(), OK)


func test_takes_a_code_as_typed_and_refuses_what_is_none() -> void:
	assert_eq(_rooms.join_room("abc"), ERR_INVALID_PARAMETER)
	assert_eq(_rooms.state, RoomService.State.IDLE)
	assert_eq(_rooms.join_room(" abc-234 "), OK)
	assert_eq(_rooms.code, CODE)
	assert_eq(_rooms.state, RoomService.State.LOOKING)
	assert_false(NetManager.is_online())


func test_joins_through_the_hosts_offer() -> void:
	_start_linking()
	assert_eq(_rooms.state, RoomService.State.LINKING)
	assert_true(NetManager.is_online())
	assert_false(NetManager.is_host())
	assert_eq(_page.on_leave.kind, SignalKind.BYE)
	EventBus.session_started.emit()
	assert_eq(_rooms.state, RoomService.State.JOINED)
	assert_eq(_page.on_leave, {}, "no goodbye to a room service any more")
	var looks: int = pulls.posts.size()
	_run_for(5.0)
	assert_eq(pulls.posts.size(), looks)
	NetManager.leave_game()
	assert_eq(_rooms.state, RoomService.State.IDLE)
	assert_eq(_rooms.code, CODE, "to try the same room again")
	assert_eq(farewells.posts.size(), 0)


func test_a_link_that_does_not_open_ends_with_the_reason() -> void:
	settings.link_seconds = 0.1
	var seen: Array[int] = []
	var note: Callable = func(_reason: StringName) -> void: seen.append(_rooms.problem)
	EventBus.session_ended.connect(note)
	_start_linking()
	await wait_seconds(0.4)
	EventBus.session_ended.disconnect(note)
	assert_eq(_rooms.state, RoomService.State.IDLE)
	assert_eq(seen, [RoomService.Problem.LINK_FAILED], "known by the time the menu hears of it")
	assert_false(NetManager.is_online())
	assert_eq(farewells.posts[0].body.kind, SignalKind.BYE)
	assert_eq(connections[0].state, WebRTCPeerConnection.STATE_CLOSED)


func test_being_turned_away_says_why() -> void:
	_look_for_room()
	_deliver([
		listed("host", SignalKind.REFUSED, {"reason": SignalKind.REASON_FULL}),
		listed("host", SignalKind.REFUSED, {"reason": SignalKind.REASON_BUILD}),
	])
	assert_eq(_rooms.state, RoomService.State.IDLE)
	assert_eq(_rooms.problem, RoomService.Problem.FULL, "the first says it all")
	assert_eq(_states, [RoomService.State.LOOKING, RoomService.State.IDLE])


func test_a_host_that_closes_while_linking_ends_the_try() -> void:
	_start_linking()
	_deliver([listed("host", SignalKind.REFUSED, {"reason": SignalKind.REASON_CLOSED})])
	assert_eq(_rooms.state, RoomService.State.IDLE)
	assert_eq(_rooms.problem, RoomService.Problem.CLOSED)
	assert_false(NetManager.is_online())
	assert_eq(_states[-2], RoomService.State.LINKING)
	assert_eq(connections[0].state, WebRTCPeerConnection.STATE_CLOSED)


func test_cancelling_tells_the_host_and_drops_late_replies() -> void:
	_look_for_room()
	_rooms._process(0.1)
	_rooms.cancel()
	assert_eq(_rooms.state, RoomService.State.IDLE)
	assert_eq(_rooms.problem, RoomService.Problem.NONE)
	assert_false(pulls.is_busy())
	assert_eq(farewells.posts[0].body.kind, SignalKind.BYE)
	assert_eq(_page.on_leave, {})
	_start_linking()
	_rooms.cancel()
	assert_eq(_rooms.state, RoomService.State.IDLE)
	assert_eq(_rooms.problem, RoomService.Problem.NONE)
	assert_eq(farewells.posts.size(), 2)
	assert_false(NetManager.is_online())
	assert_eq(connections[0].state, WebRTCPeerConnection.STATE_CLOSED, "or the host sees them join")


func test_a_try_that_is_over_leaves_nothing_for_the_next() -> void:
	_rooms.join_room(CODE)
	_rooms._process(0.1)
	sends.answer(202)
	while _rooms.state == RoomService.State.LOOKING:
		_rooms._process(0.1)
	assert_eq(_rooms.problem, RoomService.Problem.NO_ANSWER)
	assert_false(pulls.is_busy())
	_open()
	_rooms._process(0.1)
	assert_eq(pulls.posts[-1].body.token, TOKEN)
	assert_true(pulls.is_busy())


func test_each_try_is_a_new_joiner() -> void:
	_look_for_room()
	_rooms.cancel()
	_look_for_room()
	var hellos: Array[Dictionary] = sends.bodies("op", "join")
	assert_ne(hellos[0].guest, hellos[1].guest)
	assert_eq(farewells.posts[0].body.guest, hellos[0].guest)


func test_a_session_on_the_desktop_leaves_rooms_alone() -> void:
	NetManager.host_game(47790)
	NetManager.leave_game()
	assert_eq(_states, [])
