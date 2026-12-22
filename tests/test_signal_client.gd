extends GutTest
## The signalling client against a small HTTP server run by the check.

const LONG: float = 30.0
const REPLY_WAIT: float = 3.0

var _server: TCPServer
var _connection: StreamPeerTCP
var _received: String = ""
## What the server answers next: [status, body]; the last one stays.
var _answers: Array[Array] = []
## The bodies of the requests it got.
var _requests: Array[String] = []
var _client: SignalClient
## What came back: [status, reply].
var _replies: Array[Array] = []


func before_each() -> void:
	_answers = [[200, "{}"]]
	_requests.clear()
	_replies.clear()
	_received = ""
	_connection = null
	_server = TCPServer.new()
	assert_eq(_server.listen(0, "127.0.0.1"), OK)
	_client = SignalClient.new()
	_client.settings = RoomSettings.new()
	_client.settings.retry_seconds = 0.02
	_client.settings.max_retry_seconds = 0.05
	_client.settings.request_timeout_seconds = 0.3
	_client.url = "http://127.0.0.1:%d/api/signal" % _server.get_local_port()
	add_child_autofree(_client)


func after_each() -> void:
	_server.stop()


func _process(_delta: float) -> void:
	if _server == null or not _server.is_listening():
		return
	if _server.is_connection_available():
		_connection = _server.take_connection()
		_received = ""
	if _connection == null:
		return
	_connection.poll()
	if _connection.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		_read_request()


func _read_request() -> void:
	if _connection.get_available_bytes() > 0:
		_received += _connection.get_utf8_string(_connection.get_available_bytes())
		_answer_if_whole()


func _answer_if_whole() -> void:
	var parts: PackedStringArray = _received.split("\r\n\r\n", true, 1)
	if parts.size() < 2 or parts[1].length() < _length_in(parts[0]):
		return
	_requests.append(parts[1])
	_received = ""
	var answer: Array = _answers[0]
	if _answers.size() > 1:
		_answers.pop_front()
	if answer[0] == SignalClient.NO_ANSWER:
		return
	var body: String = answer[1]
	_connection.put_data((
		"HTTP/1.1 %d X\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s"
		% [answer[0], body.length(), body]
	).to_utf8_buffer())
	_connection.disconnect_from_host()
	_connection = null


func _length_in(head: String) -> int:
	for line: String in head.split("\r\n"):
		if line.to_lower().begins_with("content-length:"):
			return line.get_slice(":", 1).to_int()
	return 0


func _note(status: int, reply: Dictionary) -> void:
	_replies.append([status, reply])


func _wait_for_replies(count: int) -> void:
	await wait_until(func() -> bool: return _replies.size() >= count, REPLY_WAIT)


func test_posts_json_and_hands_back_the_reply() -> void:
	_answers = [[201, '{"code": "ABC234"}']]
	_client.post({"op": "open"}, LONG, _note)
	assert_true(_client.is_busy())
	await _wait_for_replies(1)
	assert_eq(JSON.parse_string(_requests[0]), {"op": "open"})
	assert_eq(_replies, [[201, {"code": "ABC234"}]])
	assert_false(_client.is_busy())


func test_sends_one_at_a_time_in_order() -> void:
	for i: int in 3:
		_client.post({"n": str(i)}, LONG, _note)
	await _wait_for_replies(3)
	assert_eq(_requests, ['{"n":"0"}', '{"n":"1"}', '{"n":"2"}'])


func test_tries_again_after_a_failure_that_may_pass() -> void:
	_answers = [[503, "<html>"], [429, ""], [0, ""], [202, "{}"]]
	_client.post({"op": "send"}, LONG, _note)
	await _wait_for_replies(1)
	assert_eq(_requests.size(), 4)
	assert_eq(_replies, [[202, {}]])


func test_does_not_repeat_what_was_refused() -> void:
	for status: int in [400, 401, 403, 413]:
		_requests.clear()
		_replies.clear()
		_answers = [[status, '{"error": "x"}']]
		_client.post({"op": "send"}, LONG, _note)
		await _wait_for_replies(1)
		assert_eq(_requests.size(), 1)
		assert_eq(_replies, [[status, {}]])


func test_stops_trying_at_the_deadline() -> void:
	_answers = [[503, ""]]
	_client.post({"op": "send"}, 0.3, _note)
	await _wait_for_replies(1)
	assert_eq(_replies, [[503, {}]])
	assert_gt(_requests.size(), 1)
	_requests.clear()
	_client.post({"op": "pull"}, 0.0, _note)
	await _wait_for_replies(2)
	assert_eq(_requests.size(), 1, "no time to try again")


func test_reports_a_service_that_is_not_there() -> void:
	_server.stop()
	_client.post({"op": "open"}, 0.0, _note)
	await _wait_for_replies(1)
	assert_eq(_replies, [[SignalClient.NO_ANSWER, {}]])


func test_a_success_that_cannot_be_read_is_none() -> void:
	# The last is valid to the service's JSON, but not to the engine's.
	_answers = [[200, "<html>"], [200, "[1]"], [200, ""], [200, '{"sdp": "\\ud800"}']]
	for _i: int in 4:
		_client.post({"op": "pull"}, 0.0, _note)
	await _wait_for_replies(4)
	var none: Array = [SignalClient.NO_ANSWER, {}]
	assert_eq(_replies, [none, none, none, none])


func test_tries_again_after_a_success_that_cannot_be_read() -> void:
	_answers = [[200, "<html>"], [202, "{}"]]
	_client.post({"op": "send"}, LONG, _note)
	await _wait_for_replies(1)
	assert_eq(_requests.size(), 2)
	assert_eq(_replies, [[202, {}]])


func test_nothing_comes_back_after_clear() -> void:
	_client.post({"n": "0"}, LONG, _note)
	_client.post({"n": "1"}, LONG, _note)
	_client.clear()
	assert_false(_client.is_busy())
	_client.post({"n": "2"}, LONG, _note)
	await _wait_for_replies(1)
	await wait_seconds(0.2)
	assert_eq(_replies.size(), 1)
	assert_eq(_requests[-1], '{"n":"2"}')


func test_an_answer_that_comes_after_clear_is_not_taken_for_the_next() -> void:
	_client.post({"n": "0"}, LONG, _note)
	var stopped: HTTPRequest = _client._http
	_client.clear()
	var late: PackedByteArray = '{"late": true}'.to_utf8_buffer()
	stopped.request_completed.emit(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), late)
	_client.post({"n": "1"}, LONG, _note)
	stopped.request_completed.emit(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), late)
	assert_eq(_replies, [])
	await _wait_for_replies(1)
	assert_eq(_replies, [[200, {}]])


func test_clear_drops_a_request_waiting_to_be_sent_again() -> void:
	_answers = [[503, ""]]
	_client.settings.retry_seconds = 0.2
	_client.settings.max_retry_seconds = 0.2
	_client.post({"op": "send"}, LONG, _note)
	await wait_until(func() -> bool: return _requests.size() == 1, REPLY_WAIT)
	await wait_seconds(0.05)
	_client.clear()
	await wait_seconds(0.4)
	assert_eq(_requests.size(), 1)
	assert_eq(_replies, [])


func test_a_reply_may_ask_for_more() -> void:
	_client.post(
		{"n": "0"}, LONG, func(_status: int, _reply: Dictionary) -> void:
			_client.post({"n": "1"}, LONG, _note)
	)
	await _wait_for_replies(1)
	assert_eq(_requests, ['{"n":"0"}', '{"n":"1"}'])
