extends GutTest
## One link's half of the handshake, against a real multiplayer peer and a
## fake browser connection.

const OTHER_ID: int = 77
const STEP: float = 0.1

var _settings: RoomSettings
var _rtc: WebRTCMultiplayerPeer
var _connection: FakePeerConnection
var _link: RtcLink


func before_each() -> void:
	_settings = RoomSettings.new()
	_rtc = WebRTCMultiplayerPeer.new()
	_rtc.create_server()
	_connection = FakePeerConnection.new()
	_link = RtcLink.new(_settings)
	watch_signals(_link)
	assert_eq(_link.open(_rtc, OTHER_ID, _connection, [{"urls": ["stun:x"]}]), OK)


func after_each() -> void:
	_rtc.close()


func _addresses(names: Array[String]) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for address: String in names:
		candidates.append(LinkBundle.candidate("0", 0, address))
	return {"candidates": candidates}


func _names(data: Dictionary) -> Array[String]:
	var names: Array[String] = []
	for candidate: Dictionary in data.candidates:
		names.append(candidate.name)
	return names


func _run_for(seconds: float) -> void:
	for _i: int in ceili(seconds / STEP) + 1:
		_link.tick(STEP)


func test_joins_the_session_with_droppable_channels() -> void:
	assert_true(_rtc.has_peer(OTHER_ID))
	assert_eq(_connection.configuration, {"iceServers": [{"urls": ["stun:x"]}]})
	var lifetimes: Array[Variant] = []
	for options: Dictionary in _connection.channels:
		lifetimes.append(options.get("maxPacketLifetime"))
	assert_true(lifetimes.has(_settings.unreliable_lifetime_ms))


func test_sends_its_half_once_every_address_is_known() -> void:
	_link.offer()
	_connection.find_address("near")
	_link.tick(STEP)
	assert_signal_not_emitted(_link, "bundled")
	assert_eq(_link.bundle(), {})
	_connection.gathering = WebRTCPeerConnection.GATHERING_STATE_COMPLETE
	_link.tick(STEP)
	assert_signal_emit_count(_link, "bundled", 1)
	assert_eq(_link.bundle().sdp, FakePeerConnection.OFFER_SDP)
	assert_eq(_names(_link.bundle()), ["near"])
	assert_eq(_connection.local, ["offer: " + FakePeerConnection.OFFER_SDP])


func test_does_not_wait_for_slow_addresses_but_sends_them_later() -> void:
	_link.offer()
	_connection.find_address("near")
	_run_for(_settings.gather_seconds)
	assert_signal_emit_count(_link, "bundled", 1)
	_connection.find_address("far")
	_connection.find_address("relay")
	_run_for(_settings.late_address_seconds)
	assert_signal_emit_count(_link, "addresses_found", 1)
	assert_eq(_names(get_signal_parameters(_link, "addresses_found")[0]), ["far", "relay"])
	_run_for(3.0 * _settings.late_address_seconds)
	assert_signal_emit_count(_link, "addresses_found", 1, "each goes out once")
	assert_eq(_names(_link.bundle()), ["near", "far", "relay"], "a repeat carries them all")


func test_splits_more_addresses_than_a_message_holds() -> void:
	_link.offer()
	var total: int = _settings.max_candidates + 5
	for i: int in total:
		_connection.find_address(str(i))
	_connection.gathering = WebRTCPeerConnection.GATHERING_STATE_COMPLETE
	_link.tick(STEP)
	_link.tick(STEP)
	assert_eq(_names(_link.bundle()).size(), _settings.max_candidates)
	assert_eq(_names(get_signal_parameters(_link, "addresses_found")[0]).size(), 5)


func test_leaves_out_the_empty_address_that_ends_some_lists() -> void:
	_link.offer()
	_connection.find_address("near")
	_connection.find_address("")
	_run_for(_settings.gather_seconds)
	assert_eq(_names(_link.bundle()), ["near"])


func test_answers_an_offer() -> void:
	var offer: Dictionary = LinkBundle.pack("their offer", [LinkBundle.candidate("0", 0, "them")])
	_link.accept("offer", offer)
	assert_eq(_connection.remote, ["offer: their offer"])
	assert_eq(_connection.added, ["them"])
	_run_for(_settings.gather_seconds)
	assert_eq(_link.bundle().sdp, FakePeerConnection.ANSWER_SDP)


func test_holds_addresses_that_overtake_the_description() -> void:
	_link.take_addresses(_addresses(["early"]))
	assert_eq(_connection.added, [])
	_link.accept("offer", LinkBundle.pack("their offer", []))
	assert_eq(_connection.added, ["early"])
	_link.take_addresses(_addresses(["late"]))
	assert_eq(_connection.added, ["early", "late"])
	assert_eq(_connection.added_too_early, 0)


func test_a_repeat_changes_nothing_but_adds_new_addresses() -> void:
	_link.accept("offer", LinkBundle.pack("their offer", []))
	var again: Dictionary = LinkBundle.pack("another", [LinkBundle.candidate("0", 0, "new")])
	_link.accept("offer", again)
	_link.accept("offer", again)
	assert_eq(_connection.remote, ["offer: their offer"])
	assert_eq(_connection.added, ["new"])


func test_a_repeat_has_every_address_sent_again() -> void:
	var half: Dictionary = LinkBundle.pack("their answer", [])
	_link.offer()
	_connection.find_address("near")
	_run_for(_settings.gather_seconds)
	_connection.find_address("relay")
	_link.accept("answer", half)
	_run_for(_settings.late_address_seconds)
	assert_signal_emit_count(_link, "addresses_found", 1)
	for _i: int in 5:
		_link.accept("answer", half)
		_link.tick(0.0)
	assert_signal_emit_count(_link, "addresses_found", 1, "not at once each time")
	_run_for(3.0 * _settings.late_address_seconds)
	assert_signal_emit_count(_link, "addresses_found", 2)
	assert_eq(_names(get_signal_parameters(_link, "addresses_found")[0]), ["near", "relay"])


func test_closing_ends_the_connection_itself() -> void:
	RtcLink.new(_settings).close() # nothing to close yet
	_link.close()
	assert_eq(_connection.state, WebRTCPeerConnection.STATE_CLOSED)


func test_ignores_what_is_malformed_or_endless() -> void:
	_link.accept("offer", {"sdp": 5, "candidates": []})
	_link.take_addresses({"candidates": "x"})
	assert_eq(_connection.remote, [])
	_link.accept("offer", LinkBundle.pack("their offer", []))
	for i: int in 2 * _settings.max_candidates_per_link:
		_link.take_addresses(_addresses([str(i)]))
	assert_eq(_connection.added.size(), _settings.max_candidates_per_link)
