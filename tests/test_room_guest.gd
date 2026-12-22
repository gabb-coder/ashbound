extends RoomCase
## A joiner's way from a code to an open link.

const STEP: float = 0.1
const PEER_ID: int = 4711

var _guest: RoomGuest
var _problems: Array[int] = []
var _offered: Array[WebRTCMultiplayerPeer] = []


func before_each() -> void:
	super()
	add_child_autofree(mailbox)
	_problems.clear()
	_offered.clear()
	_guest = RoomGuest.new(settings, mailbox, CODE, BUILD, make_connection)
	_guest.failed.connect(func(problem: int) -> void: _problems.append(problem))
	_guest.offered.connect(func(rtc: WebRTCMultiplayerPeer) -> void: _offered.append(rtc))


func after_each() -> void:
	for rtc: WebRTCMultiplayerPeer in _offered:
		rtc.close()
	super()


func _run_for(seconds: float) -> void:
	for _i: int in ceili(seconds / STEP) + 1:
		_guest.tick(STEP)
		# An empty mailbox.
		if pulls.is_busy():
			pulls.answer(200, {"messages": []})


func _hellos() -> Array[Dictionary]:
	return sends.bodies("op", "join")


func _knock() -> void:
	_guest.tick(STEP)
	sends.answer(202, {"guest": _hellos()[0].guest, "iceServers": ICE_SERVERS})


func _host_sends(kind: String, data: Dictionary = {}) -> void:
	_guest.take(message(RoomGuest.HOST_BOX, kind, data))


func test_knocks_with_a_key_of_its_own() -> void:
	_guest.tick(STEP)
	var hello_body: Dictionary = _hellos()[0]
	assert_eq(hello_body.code, CODE)
	assert_eq(hello_body.build, BUILD)
	assert_eq((hello_body.guest as String).length(), 2 * RoomGuest.KEY_BYTES)
	assert_true((hello_body.guest as String).is_valid_hex_number())
	var other: RoomGuest = RoomGuest.new(settings, mailbox, CODE, BUILD, make_connection)
	assert_ne(other.bye_body().guest, hello_body.guest)


func test_repeats_the_same_hello_until_it_is_answered() -> void:
	_guest.tick(STEP)
	_run_for(2.0 * settings.hello_repeat_seconds)
	assert_eq(_hellos().size(), 1, "the first is still on its way")
	sends.answer(202, {"iceServers": ICE_SERVERS})
	_run_for(settings.hello_repeat_seconds)
	assert_eq(_hellos().size(), 2)
	assert_eq(_hellos()[0], _hellos()[1])
	sends.answer(202)
	_host_sends(SignalKind.OFFER, offer(PEER_ID))
	_run_for(2.0 * settings.hello_repeat_seconds)
	assert_eq(_hellos().size(), 2)


func test_looks_in_its_mailbox_once_it_has_one() -> void:
	_run_for(1.0)
	assert_eq(pulls.posts.size(), 0)
	_knock()
	_run_for(3.0 * settings.poll_seconds)
	assert_between(pulls.posts.size(), 3, 4)
	assert_eq(pulls.posts[0].body.guest, _hellos()[0].guest)


func test_answers_the_hosts_offer() -> void:
	_knock()
	_host_sends(SignalKind.ICE, bundle("", ["early"]))
	_host_sends(SignalKind.OFFER, offer(PEER_ID, ["them"]))
	assert_eq(_offered.size(), 1)
	assert_eq(_offered[0].get_unique_id(), PEER_ID)
	assert_true(_offered[0].has_peer(NetManager.HOST_PEER_ID))
	assert_eq(connections[0].configuration, {"iceServers": ICE_SERVERS})
	assert_eq(connections[0].added, ["early", "them"])
	connections[0].find_address("me")
	_run_for(settings.gather_seconds)
	var answers: Array[Dictionary] = sends.bodies("kind", SignalKind.ANSWER)
	assert_eq(answers.size(), 1)
	assert_eq(answers[0].code, CODE)
	assert_eq(answers[0].data.sdp, FakePeerConnection.ANSWER_SDP)
	assert_eq(addresses_in(answers[0].data), ["me"])
	connections[0].find_address("relay")
	_run_for(settings.late_address_seconds)
	assert_eq(sends.bodies("kind", SignalKind.ICE).size(), 1)


func test_answers_again_when_the_host_repeats_its_offer() -> void:
	_knock()
	_host_sends(SignalKind.OFFER, offer(PEER_ID))
	_host_sends(SignalKind.OFFER, offer(PEER_ID))
	assert_eq(sends.bodies("kind", SignalKind.ANSWER).size(), 0, "not ready yet")
	_run_for(settings.gather_seconds)
	_host_sends(SignalKind.OFFER, offer(PEER_ID, ["new"]))
	assert_eq(sends.bodies("kind", SignalKind.ANSWER).size(), 2)
	assert_eq(connections.size(), 1)
	assert_eq(connections[0].added, ["new"])


func test_tells_a_stuck_answer_from_a_link_that_failed() -> void:
	_knock()
	_host_sends(SignalKind.OFFER, offer(PEER_ID))
	_run_for(settings.gather_seconds)
	assert_eq(_guest.link_problem(), RoomService.Problem.SERVICE_DOWN, "still being posted")
	sends.answer(503)
	assert_eq(_guest.link_problem(), RoomService.Problem.SERVICE_DOWN)
	_host_sends(SignalKind.OFFER, offer(PEER_ID))
	sends.answer(202)
	assert_eq(_guest.link_problem(), RoomService.Problem.LINK_FAILED)


func test_gives_up_when_no_host_answers() -> void:
	_knock()
	_run_for(settings.answer_wait_seconds - 1.0)
	assert_eq(_problems, [])
	_run_for(1.0)
	assert_eq(_problems[0], RoomService.Problem.NO_ANSWER)
	assert_eq(farewells.bodies("kind", SignalKind.BYE).size(), _problems.size())


func test_blames_the_service_when_it_cannot_read_its_mailbox() -> void:
	_knock()
	_guest.tick(STEP)
	pulls.answer(503)
	for _i: int in ceili(settings.answer_wait_seconds / STEP):
		_guest.tick(STEP)
	assert_eq(_problems[0], RoomService.Problem.SERVICE_DOWN)


func test_blames_the_service_when_the_first_hello_is_not_taken() -> void:
	_guest.tick(STEP)
	sends.answer(503)
	assert_eq(_problems, [RoomService.Problem.SERVICE_DOWN])


func test_a_repeated_hello_that_is_not_taken_changes_nothing() -> void:
	_knock()
	_run_for(settings.hello_repeat_seconds)
	sends.answer(503)
	assert_eq(_problems, [])


func test_hears_why_it_was_turned_away() -> void:
	_knock()
	for reason: String in ["full", "build", "closed", "whatever"]:
		_host_sends(SignalKind.REFUSED, {"reason": reason})
	_host_sends(SignalKind.BYE)
	assert_eq(_problems, [
		RoomService.Problem.FULL, RoomService.Problem.OTHER_BUILD, RoomService.Problem.CLOSED,
		RoomService.Problem.CLOSED, RoomService.Problem.CLOSED,
	])


func test_ignores_offers_that_make_no_sense() -> void:
	_knock()
	for peer: Variant in [null, 0, 1, "x", 1.5, 3e9]:
		var wrong: Dictionary = offer(PEER_ID)
		wrong["peer"] = peer
		_host_sends(SignalKind.OFFER, wrong)
	_host_sends(SignalKind.OFFER, {"peer": PEER_ID, "sdp": "", "candidates": []})
	_guest.take(message(ANNA, SignalKind.OFFER, offer(PEER_ID)))
	assert_eq(_offered.size(), 0)
	assert_eq(_problems, [])
	_host_sends(SignalKind.OFFER, offer(PEER_ID))
	assert_eq(_offered.size(), 1, "a good one still counts")
