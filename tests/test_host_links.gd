extends RoomCase
## How a host lets newcomers in. The multiplayer peer is a real one.

const STEP: float = 0.1

var _rtc: WebRTCMultiplayerPeer
var _links: HostLinks
## Everything told to newcomers: [to, kind, data].
var _told: Array[Array] = []


func before_each() -> void:
	super()
	GameState.add_player(NetManager.HOST_PEER_ID)
	_told.clear()
	_rtc = WebRTCMultiplayerPeer.new()
	_rtc.create_server()
	_links = HostLinks.new(_rtc, settings, BUILD)
	_links.ice_servers = ICE_SERVERS
	_links.make_connection = make_connection
	_links.told.connect(
		func(to: String, kind: String, data: Dictionary) -> void: _told.append([to, kind, data])
	)


func after_each() -> void:
	super()
	_rtc.close()


func _run_for(seconds: float) -> void:
	for _i: int in ceili(seconds / STEP) + 1:
		_links.tick(STEP)
		_rtc.poll()


func _kinds(to: String) -> Array[String]:
	var kinds: Array[String] = []
	for told: Array in _told:
		if told[0] == to:
			kinds.append(told[1])
	return kinds


func _fill_seats(players: int) -> void:
	for i: int in players:
		GameState.add_player(1000 + i)


func test_makes_a_newcomer_an_offer() -> void:
	_links.take(hello(ANNA))
	assert_true(_links.is_linking())
	assert_eq(connections[0].configuration, {"iceServers": ICE_SERVERS})
	connections[0].find_address("near")
	_run_for(settings.gather_seconds)
	assert_eq(_kinds(ANNA), [SignalKind.OFFER])
	var data: Dictionary = _told[0][2]
	assert_eq(data.sdp, FakePeerConnection.OFFER_SDP)
	assert_eq(addresses_in(data), ["near"])
	assert_true(_rtc.has_peer(data.peer), "the id the joiner is to take")


func test_repeats_the_same_offer_for_a_repeated_hello() -> void:
	_links.take(hello(ANNA))
	_links.take(hello(ANNA))
	assert_eq(_told, [], "nothing to repeat yet")
	_run_for(settings.hello_repeat_seconds)
	_links.take(hello(ANNA))
	assert_eq(_kinds(ANNA), [SignalKind.OFFER, SignalKind.OFFER])
	assert_eq(_told[0][2], _told[1][2])
	assert_eq(connections.size(), 1)


func test_links_up_and_forgets_the_newcomer() -> void:
	_links.take(hello(ANNA))
	_run_for(settings.gather_seconds)
	_links.take(message(ANNA, SignalKind.ICE, bundle("", ["early"])))
	_links.take(message(ANNA, SignalKind.ANSWER, bundle(FakePeerConnection.ANSWER_SDP, ["them"])))
	assert_eq(connections[0].remote, ["answer: " + FakePeerConnection.ANSWER_SDP])
	assert_eq(connections[0].added, ["early", "them"])
	watch_signals(_rtc)
	connections[0].state = WebRTCPeerConnection.STATE_CONNECTED
	_rtc.poll()
	assert_signal_emitted(_rtc, "peer_connected")
	assert_false(_links.is_linking())
	_links.take(hello(ANNA))
	assert_eq(connections.size(), 1, "a late hello of someone who is here opens nothing")
	_run_for(2.0 * settings.seat_hold_seconds)
	assert_eq(_rtc.get_peers().size(), 1, "and their link is left alone")


func test_a_goodbye_that_comes_after_the_link_opened_still_counts() -> void:
	_links.take(hello(ANNA))
	_links.take(hello(BEN))
	for connection: FakePeerConnection in connections:
		connection.state = WebRTCPeerConnection.STATE_CONNECTED
	_rtc.poll()
	assert_eq(_rtc.get_peers().size(), 2)
	watch_signals(_rtc)
	_links.take(message(ANNA, SignalKind.BYE))
	_rtc.poll()
	assert_signal_emit_count(_rtc, "peer_disconnected", 1)
	assert_eq(connections[0].state, WebRTCPeerConnection.STATE_CLOSED)
	assert_eq(connections[1].state, WebRTCPeerConnection.STATE_CONNECTED, "ben stays")
	_links.take(message(ANNA, SignalKind.BYE))
	_rtc.poll()
	assert_eq(_rtc.get_peers().size(), 1)


func test_sends_addresses_found_after_the_offer() -> void:
	_links.take(hello(ANNA))
	_run_for(settings.gather_seconds)
	connections[0].find_address("relay")
	_run_for(settings.late_address_seconds)
	assert_eq(_kinds(ANNA), [SignalKind.OFFER, SignalKind.ICE])
	assert_eq(addresses_in(_told[1][2]), ["relay"])


func test_a_goodbye_frees_the_seat_at_once() -> void:
	_fill_seats(GameState.MAX_PLAYERS - 2)
	_links.take(hello(ANNA))
	_links.take(hello(BEN))
	assert_eq(connections.size(), 1, "ben waits for the last seat")
	_links.take(message(ANNA, SignalKind.BYE))
	assert_false(_links.is_linking())
	assert_eq(_rtc.get_peers().size(), 0)
	assert_eq(connections[0].state, WebRTCPeerConnection.STATE_CLOSED)
	_links.take(hello(BEN))
	assert_eq(connections.size(), 2)
	assert_eq(_told, [], "and was never told it was full")


func test_an_unfinished_link_gives_its_seat_back() -> void:
	_links.take(hello(ANNA))
	_run_for(settings.seat_hold_seconds + STEP)
	assert_false(_links.is_linking())
	assert_eq(_rtc.get_peers().size(), 0)
	_links.take(hello(ANNA))
	assert_true(_links.is_linking(), "still there, so another try")


func test_a_link_the_browser_reports_as_failed_gives_its_seat_back() -> void:
	_links.take(hello(ANNA))
	connections[0].state = WebRTCPeerConnection.STATE_FAILED
	_run_for(2.0 * STEP)
	assert_false(_links.is_linking())


func test_tells_a_fifth_player_that_the_session_is_full() -> void:
	_fill_seats(GameState.MAX_PLAYERS - 1)
	_links.take(hello(ANNA))
	assert_eq(_told, [[ANNA, SignalKind.REFUSED, {"reason": SignalKind.REASON_FULL}]])
	assert_eq(connections.size(), 0)


func test_tells_a_player_of_another_build() -> void:
	_links.take(hello(ANNA, 0.0, "other"))
	_links.take(message(BEN, SignalKind.HELLO))
	assert_eq(_told[0], [ANNA, SignalKind.REFUSED, {"reason": SignalKind.REASON_BUILD}])
	assert_eq(_told[1], [BEN, SignalKind.REFUSED, {"reason": SignalKind.REASON_BUILD}])


func test_ignores_old_hellos_strangers_and_unknown_kinds() -> void:
	_links.take(hello(ANNA, settings.max_hello_age() + 1.0))
	_links.take(message(ANNA, SignalKind.ANSWER, bundle("x")))
	_links.take(message(ANNA, SignalKind.ICE, bundle("x", ["y"])))
	_links.take(message(ANNA, "dance"))
	assert_eq(connections.size(), 0)
	assert_eq(_told, [])


func test_turns_away_those_still_linking_up() -> void:
	_links.take(hello(ANNA))
	_links.turn_away_all()
	assert_eq(_told, [[ANNA, SignalKind.REFUSED, {"reason": SignalKind.REASON_CLOSED}]])
	assert_false(_links.is_linking())
	assert_eq(_rtc.get_peers().size(), 0)
