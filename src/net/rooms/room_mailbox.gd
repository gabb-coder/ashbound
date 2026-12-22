class_name RoomMailbox
extends Node
## This peer's exchange with the signalling service: sends its messages,
## and looks in its mailbox for those of others.

## A message not seen before came in.
signal arrived(message: SignalInbox.Message)
## The service no longer accepts this peer's claim on its mailbox.
signal locked_out
## Every goodbye has been sent, or given up on.
signal goodbyes_said

const UNAUTHORIZED: int = 401

var settings: RoomSettings
## Fields that prove to the service whose mailbox this is, sent with every
## pull and message.
var proof: Dictionary = {}

## The lines to the service. Reading has its own, so that a slow read holds
## up no answer, and so have goodbyes, which outlive what they end. Checks
## put their own here before this enters the tree.
var pulls: SignalClient
var sends: SignalClient
var farewells: SignalClient

var _inbox: SignalInbox


func _ready() -> void:
	_inbox = SignalInbox.new(settings.max_pulls_in_a_row)
	pulls = _ready_line(pulls)
	sends = _ready_line(sends)
	farewells = _ready_line(farewells)


func use_url(url: String) -> void:
	for line: SignalClient in [pulls, sends, farewells]:
		line.url = url


## Sends a request that is not a message, such as "open"; see
## SignalClient.post().
func request(body: Dictionary, keep_trying_seconds: float, done: Callable) -> void:
	sends.post(body, keep_trying_seconds, done)


## Sends a message (SignalKind). The host names the mailbox it goes to; a
## joiner's messages all go to the host.
func send(kind: String, data: Dictionary, to: String = "", done: Callable = Callable()) -> void:
	sends.post(message_body(kind, data, to), settings.link_seconds, done)


## Drops every request and message that has not been answered yet.
func drop_sends() -> void:
	sends.clear()


## Sends a last message, which close() does not stop.
func say_goodbye(kind: String, data: Dictionary, to: String = "") -> void:
	var body: Dictionary = message_body(kind, data, to)
	farewells.post(body, settings.request_timeout_seconds, _on_goodbye_reply)


func is_saying_goodbye() -> bool:
	return farewells.is_busy()


func message_body(kind: String, data: Dictionary, to: String = "") -> Dictionary:
	var body: Dictionary = {"op": "send", "kind": kind, "data": data}
	if not to.is_empty():
		body["to"] = to
	body.merge(proof)
	return body


## Looks for messages when the last look was `period` seconds ago.
func look(delta: float, period: float) -> void:
	if _inbox.failing_seconds > 0.0:
		period = minf(period, settings.idle_poll_seconds)
	if not _inbox.tick(delta, period) or pulls.is_busy():
		return
	var acks: Array[String] = _inbox.acks()
	var body: Dictionary = {"op": "pull", "ack": acks}
	body.merge(proof)
	pulls.post(body, 0.0, _on_pulled.bind(acks))


## How long looking has been failing, s; 0 while it works.
func failing_seconds() -> float:
	return _inbox.failing_seconds


## Stops everything but goodbyes, ready for another room.
func close() -> void:
	pulls.clear()
	sends.clear()
	_inbox = SignalInbox.new(settings.max_pulls_in_a_row)


func _on_pulled(status: int, reply: Dictionary, acks: Array[String]) -> void:
	if not SignalClient.is_success(status):
		_inbox.failed()
		if status == UNAUTHORIZED:
			locked_out.emit()
		return
	var inbox: SignalInbox = _inbox
	for message: SignalInbox.Message in inbox.take(acks, reply):
		# One of them may have ended what the rest were about.
		if inbox == _inbox:
			arrived.emit(message)


func _on_goodbye_reply(_status: int, _reply: Dictionary) -> void:
	if not farewells.is_busy():
		goodbyes_said.emit()


func _ready_line(line: SignalClient) -> SignalClient:
	if line == null:
		line = SignalClient.new()
	line.settings = settings
	add_child(line)
	return line
