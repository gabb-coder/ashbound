class_name SignalClient
extends Node
## Posts requests to the signalling service, one at a time and in order,
## and sends one again when it failed in a way that may pass.

## The status reported when no answer came at all.
const NO_ANSWER: int = 0
const TOO_MANY_REQUESTS: int = 429
const MILLISECONDS_PER_SECOND: float = 1000.0

class Request:
	extends RefCounted
	var body: String = ""
	var done: Callable
	var give_up_at: float = 0.0
	var failures: int = 0

var url: String = ""
var settings: RoomSettings = preload("res://src/net/rooms/default_rooms.tres")

var _http: HTTPRequest
var _waiting: Array[Request] = []
## The request being sent, or waiting to be sent again.
var _current: Request
var _retry_at: float = INF


func _ready() -> void:
	_connect_line()


func _process(_delta: float) -> void:
	if _now() >= _retry_at:
		_send()


## Sends `body` once what was posted before it is done with. Failures that
## may pass are retried until `keep_trying_seconds` from now. `done` is then
## called with the HTTP status and the reply, which is empty unless the
## request succeeded. NO_ANSWER stands for no answer, and for a success that
## holds no JSON object: that is not from the service, or cannot be read.
func post(body: Dictionary, keep_trying_seconds: float, done: Callable = Callable()) -> void:
	var request: Request = Request.new()
	request.body = JSON.stringify(body)
	request.done = done
	request.give_up_at = _now() + keep_trying_seconds
	_waiting.append(request)
	_send_next()


## Whether anything posted is still to be dealt with.
func is_busy() -> bool:
	return _current != null or not _waiting.is_empty()


## Drops everything posted. None of it is answered any more.
func clear() -> void:
	_waiting.clear()
	if _current != null:
		_current = null
		_retry_at = INF
		_connect_line()


static func is_success(status: int) -> bool:
	@warning_ignore("integer_division")
	return status / 100 == 2


## Whether a request that failed with `status` may work a moment later.
static func may_pass(status: int) -> bool:
	return status == NO_ANSWER or status == TOO_MANY_REQUESTS or status >= 500


## Makes the request node anew. One that is told to stop can still report
## what it had just finished, which would pass for the answer to the next.
func _connect_line() -> void:
	if _http != null:
		_http.request_completed.disconnect(_on_request_completed)
		_http.queue_free()
	_http = HTTPRequest.new()
	_http.timeout = settings.request_timeout_seconds
	# A browser unpacks a compressed answer itself, and unpacking it a second
	# time fails.
	_http.accept_gzip = false
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)


func _send_next() -> void:
	if _current == null and not _waiting.is_empty():
		_current = _waiting.pop_front()
		_send()


func _send() -> void:
	_retry_at = INF
	var headers: PackedStringArray = ["Content-Type: application/json"]
	if _http.request(url, headers, HTTPClient.METHOD_POST, _current.body) != OK:
		_take_answer(NO_ANSWER, "")


func _on_request_completed(
	result: int, status: int, _headers: PackedStringArray, body: PackedByteArray
) -> void:
	if result == HTTPRequest.RESULT_SUCCESS:
		_take_answer(status, body.get_string_from_utf8())
	else:
		_take_answer(NO_ANSWER, "")


func _take_answer(status: int, text: String) -> void:
	var reply: Variant = _parse(text) if is_success(status) else {}
	if reply == null:
		status = NO_ANSWER
		reply = {}
	if not is_success(status) and may_pass(status):
		_current.failures += 1
		var retry_at: float = _now() + settings.retry_delay(_current.failures)
		if retry_at < _current.give_up_at:
			_retry_at = retry_at
			return
	var done: Callable = _current.done
	_current = null
	if done.is_valid():
		done.call(status, reply)
	_send_next()


## The JSON object that `text` is, or null.
static func _parse(text: String) -> Variant:
	# JSON.parse_string() would log an error for a reply that is not JSON.
	var json: JSON = JSON.new()
	if json.parse(text) == OK and json.data is Dictionary:
		return json.data
	return null


func _now() -> float:
	return Time.get_ticks_msec() / MILLISECONDS_PER_SECOND
