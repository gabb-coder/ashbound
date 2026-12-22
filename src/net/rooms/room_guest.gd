class_name RoomGuest
extends RefCounted
## The joiner's side of a room: knocks until the host makes an offer, then
## answers it and opens the link.

const KEY_BYTES: int = 16
const HIGHEST_PEER_ID: int = 0x7FFFFFFF
## Whose messages a joiner's mailbox holds.
const HOST_BOX: String = "host"

## The host made an offer, and `rtc` is on its way to it.
signal offered(rtc: WebRTCMultiplayerPeer)
## It will not come to a link. `problem` is a RoomService.Problem.
signal failed(problem: int)

var _settings: RoomSettings
var _mailbox: RoomMailbox
var _build: String
var _make_connection: Callable
var _link: RtcLink
var _ice_servers: Array = []
var _is_linking: bool = false
var _is_over: bool = false
## Whether the service has passed on a hello, and how long ago the first
## was.
var _was_passed_on: bool = false
var _since_passed_on: float = 0.0
## A hello is on its way to the service.
var _is_knocking: bool = false
var _since_knock: float = INF
## An answer is on its way to the service, how long ago the last one was
## dealt with, and whether the service has taken any.
var _is_answering: bool = false
var _since_answered: float = 0.0
var _was_answer_taken: bool = false
## How long the service could not be read from while linking.
var _unheard_seconds: float = 0.0


## Goes for the room `code` stands for; see RoomHost for the last two.
func _init(
	settings: RoomSettings, mailbox: RoomMailbox, code: String, build: String,
	make_connection: Callable
) -> void:
	_settings = settings
	_mailbox = mailbox
	_build = build
	_make_connection = make_connection
	# The secret that opens this joiner's own mailbox. Made here rather than
	# by the service, so that a repeated first hello is not a second joiner.
	var key: String = Crypto.new().generate_random_bytes(KEY_BYTES).hex_encode()
	mailbox.proof = {"guest": key, "code": code}
	_link = RtcLink.new(settings)
	_link.bundled.connect(_send_answer)
	_link.addresses_found.connect(_on_addresses_found)


func tick(delta: float) -> void:
	if _is_over:
		return
	if _is_linking:
		_tick_linking(delta)
	else:
		_tick_knocking(delta)
	if _was_passed_on and not _is_over:
		_mailbox.look(delta, _settings.poll_seconds)


func take(message: SignalInbox.Message) -> void:
	if message.from != HOST_BOX or _is_over:
		return
	match message.kind:
		SignalKind.OFFER:
			_take_offer(message.data)
		SignalKind.ICE:
			_link.take_addresses(message.data)
		SignalKind.REFUSED:
			_fail(_problem_of(str(message.data.get("reason", ""))))
		SignalKind.BYE:
			_fail(RoomService.Problem.CLOSED)


## Ends the try, along with a link that has not opened. Without a word to
## the host, which is what say_bye() is for.
func give_up() -> void:
	_is_over = true
	_link.close()


## Tells the host not to wait, so that its seat is free at once.
func say_bye() -> void:
	_mailbox.say_goodbye(SignalKind.BYE, {})


## The request that does the same from a page that is going away.
func bye_body() -> Dictionary:
	return _mailbox.message_body(SignalKind.BYE, {})


## Why the link did not open in time. Both sides need the service until it
## does, so the network gets the blame only if that worked.
func link_problem() -> RoomService.Problem:
	var is_answer_stuck: bool = not _was_answer_taken and not _link.bundle().is_empty()
	var is_deaf: bool = _mailbox.failing_seconds() > 0.0
	if is_answer_stuck or is_deaf or _unheard_seconds >= _settings.trouble_seconds:
		return RoomService.Problem.SERVICE_DOWN
	return RoomService.Problem.LINK_FAILED


func _fail(problem: RoomService.Problem) -> void:
	give_up()
	failed.emit(problem)


func _tick_linking(delta: float) -> void:
	_link.tick(delta)
	if _mailbox.failing_seconds() > 0.0:
		_unheard_seconds += delta
	_since_answered += delta
	if _since_answered >= _settings.hello_repeat_seconds:
		_answer_again()


func _tick_knocking(delta: float) -> void:
	_since_knock += delta
	if not _is_knocking and _since_knock >= _settings.hello_repeat_seconds:
		_is_knocking = true
		var hello: Dictionary = {"op": "join", "build": _build}
		hello.merge(_mailbox.proof)
		_mailbox.request(hello, _settings.reach_service_seconds, _on_knock_reply)
	if _was_passed_on:
		_since_passed_on += delta
		if _since_passed_on >= _settings.answer_wait_seconds:
			var cannot_read: bool = _mailbox.failing_seconds() > 0.0
			say_bye()
			_fail(RoomService.Problem.SERVICE_DOWN if cannot_read else RoomService.Problem.NO_ANSWER)


func _on_knock_reply(status: int, reply: Dictionary) -> void:
	_is_knocking = false
	_since_knock = 0.0
	if SignalClient.is_success(status):
		if not _was_passed_on and reply.get("iceServers") is Array:
			_ice_servers = reply.iceServers
		_was_passed_on = true
	elif not _was_passed_on:
		push_warning("The room service did not pass on a hello: status %d" % status)
		_fail(RoomService.Problem.SERVICE_DOWN)


func _take_offer(data: Dictionary) -> void:
	if _is_linking:
		# A host repeats its offer when it has not had the answer.
		_link.take_addresses(data)
		_answer_again()
		return
	if (
		not LinkBundle.is_whole(data.get("peer"), 2, HIGHEST_PEER_ID)
		or not LinkBundle.is_valid(data, _settings)
	):
		push_warning("Ignored a malformed offer")
		return
	var rtc: WebRTCMultiplayerPeer = WebRTCMultiplayerPeer.new()
	var error: Error = rtc.create_client(int(data.peer))
	if error == OK:
		var connection: WebRTCPeerConnection = _make_connection.call()
		error = _link.open(rtc, NetManager.HOST_PEER_ID, connection, _ice_servers)
	if error != OK:
		push_warning("Could not start a link: %s" % error_string(error))
		_fail(RoomService.Problem.LINK_FAILED)
		return
	_is_linking = true
	# A hello that hangs would hold up the answer.
	_mailbox.drop_sends()
	offered.emit(rtc)
	_link.accept(SignalKind.OFFER, data)


## Until the link opens, there is no telling whether the host got the answer.
func _answer_again() -> void:
	var bundle: Dictionary = _link.bundle()
	if not _is_answering and not bundle.is_empty():
		_send_answer(bundle)


func _send_answer(bundle: Dictionary) -> void:
	_is_answering = true
	_mailbox.send(SignalKind.ANSWER, bundle, "", _on_answer_reply)


func _on_answer_reply(status: int, _reply: Dictionary) -> void:
	_is_answering = false
	_since_answered = 0.0
	if SignalClient.is_success(status):
		_was_answer_taken = true


func _on_addresses_found(more: Dictionary) -> void:
	_mailbox.send(SignalKind.ICE, more)


static func _problem_of(reason: String) -> RoomService.Problem:
	match reason:
		SignalKind.REASON_FULL:
			return RoomService.Problem.FULL
		SignalKind.REASON_BUILD:
			return RoomService.Problem.OTHER_BUILD
	return RoomService.Problem.CLOSED
