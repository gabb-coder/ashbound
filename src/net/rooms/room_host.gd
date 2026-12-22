class_name RoomHost
extends RefCounted
## The host's side of a room: gets it a code, keeps that valid while the
## room is open, looks for newcomers and lets them in (HostLinks).

## The room has a code and looks for newcomers.
signal opened
## The service gave no code.
signal failed
## The room has stopped looking for newcomers. open() lets them in again.
signal closed
## `is_in_trouble` changed.
signal trouble_changed

## The peer the session runs on, open once the room is.
var rtc: WebRTCMultiplayerPeer = WebRTCMultiplayerPeer.new()
## The service has stopped answering, so that no newcomer can be seen.
var is_in_trouble: bool = false

var _settings: RoomSettings
var _mailbox: RoomMailbox
var _lease: RoomLease
var _links: HostLinks


## `build` is the version of the game newcomers have to share, and
## `make_connection` makes each new WebRTCPeerConnection.
func _init(
	settings: RoomSettings, mailbox: RoomMailbox, build: String, make_connection: Callable
) -> void:
	_settings = settings
	_mailbox = mailbox
	_lease = RoomLease.new(settings)
	_links = HostLinks.new(rtc, settings, build)
	_links.make_connection = make_connection
	_links.told.connect(_on_links_told)
	EventBus.player_joined.connect(_lease.player_joined.unbind(1))
	EventBus.player_left.connect(_lease.player_left.unbind(1))


## Asks for a code; opened or failed follows. A room that was open before
## gets the same one if its claim still holds.
func open() -> void:
	_ask_for_code(_on_open_reply)


## The same under a code that nobody has yet. The old one is of no use from
## here on, and those still linking up by it are turned away.
func open_anew() -> void:
	stop()
	_lease.token = ""
	open()


func code() -> String:
	return _lease.code


## `is_page_hidden`: nobody is looking at this host's game.
func tick(delta: float, is_page_hidden: bool) -> void:
	_lease.tick(delta, is_page_hidden and GameState.player_count() <= 1)
	_links.tick(delta)
	if _lease.is_over() and not _links.is_linking():
		close()
		return
	if _lease.needs_renewal():
		_lease.put_off_renewal()
		_ask_for_code(_on_renew_reply)
	_mailbox.look(delta, _lease.poll_period(_links.is_linking(), GameState.is_full()))
	_set_trouble(_mailbox.failing_seconds() >= _settings.trouble_seconds)


func take(message: SignalInbox.Message) -> void:
	_links.take(message)


## Stops looking for newcomers, for good unless open() is called again, and
## turns away those not linked up yet.
func stop() -> void:
	_links.turn_away_all()
	_mailbox.close()
	is_in_trouble = false


## Closes the room to newcomers while the session goes on.
func close() -> void:
	stop()
	closed.emit()


func _ask_for_code(done: Callable) -> void:
	var body: Dictionary = {"op": "open"}
	if not _lease.token.is_empty():
		body["token"] = _lease.token
	_mailbox.request(body, _settings.reach_service_seconds, done)


func _on_open_reply(status: int, reply: Dictionary) -> void:
	if status == RoomMailbox.UNAUTHORIZED and not _lease.token.is_empty():
		# The old code has run out. Ask for another.
		_lease.token = ""
		open()
	elif _take_grant(status, reply):
		_lease.open()
		if rtc.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			rtc.create_server()
		opened.emit()
	else:
		push_warning("The room service gave no code: status %d" % status)
		failed.emit()


func _on_renew_reply(status: int, reply: Dictionary) -> void:
	if not _take_grant(status, reply) and status == RoomMailbox.UNAUTHORIZED:
		close()


func _take_grant(status: int, reply: Dictionary) -> bool:
	if not _lease.take_grant(status, reply):
		return false
	_mailbox.proof = {"token": _lease.token}
	_links.ice_servers = _lease.ice_servers
	return true


func _set_trouble(trouble: bool) -> void:
	if trouble != is_in_trouble:
		is_in_trouble = trouble
		trouble_changed.emit()


func _on_links_told(to: String, kind: String, data: Dictionary) -> void:
	if kind == SignalKind.REFUSED:
		_mailbox.say_goodbye(kind, data, to)
	else:
		_mailbox.send(kind, data, to)
