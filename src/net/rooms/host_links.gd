class_name HostLinks
extends RefCounted
## Answers those who knock on a host's room: gives them seats or turns them
## away, and opens a link to each who is let in. RoomHost carries its
## messages.

## Something to send to the newcomer whose mailbox address is `to`.
signal told(to: String, kind: String, data: Dictionary)

## Servers that help a link find its way, as the service last gave them.
## New links use the latest.
var ice_servers: Array = []
## Makes each new WebRTCPeerConnection. To be set before anyone knocks.
var make_connection: Callable

var _rtc: WebRTCMultiplayerPeer
var _settings: RoomSettings
var _seats: SeatBook
var _links: Dictionary[String, RtcLink] = {}
## Peer ids of those in the session, by mailbox address.
var _linked: Dictionary[String, int] = {}


## `rtc` is the open server peer the session runs on, `build` the version of
## the game that newcomers have to share.
func _init(rtc: WebRTCMultiplayerPeer, settings: RoomSettings, build: String) -> void:
	_rtc = rtc
	_settings = settings
	_seats = SeatBook.new(settings, build, GameState.MAX_PLAYERS)
	rtc.peer_connected.connect(_on_linked)
	rtc.peer_disconnected.connect(_on_unlinked)


func is_linking() -> bool:
	return not _links.is_empty()


func take(message: SignalInbox.Message) -> void:
	match message.kind:
		SignalKind.HELLO:
			_take_hello(message)
		SignalKind.BYE:
			_seats.finish(message.from)
			_drop(message.from)
			_disconnect(message.from)
		SignalKind.ANSWER when _links.has(message.from):
			_links[message.from].accept(SignalKind.ANSWER, message.data)
		SignalKind.ICE when _links.has(message.from):
			_links[message.from].take_addresses(message.data)


func tick(delta: float) -> void:
	_seats.tick(delta)
	for from: String in _links.keys():
		var link: RtcLink = _links[from]
		link.tick(delta)
		# The peer forgets a link the browser reports as failed.
		if link.age > _settings.seat_hold_seconds or not _rtc.has_peer(link.peer_id):
			_seats.free_seat(from)
			_drop(from)


## Turns away everyone who is still linking up.
func turn_away_all() -> void:
	for from: String in _links.keys():
		told.emit(from, SignalKind.REFUSED, {"reason": SignalKind.REASON_CLOSED})
		_seats.finish(from)
		_drop(from)


func _take_hello(message: SignalInbox.Message) -> void:
	var from: String = message.from
	var build: String = str(message.data.get("build", ""))
	match _seats.hello(from, build, message.age, GameState.player_count()):
		SeatBook.Reply.SEAT:
			_open_link(from)
		SeatBook.Reply.REPEAT:
			var bundle: Dictionary = _links[from].bundle()
			if not bundle.is_empty():
				_send_offer(bundle, from)
		SeatBook.Reply.FULL:
			told.emit(from, SignalKind.REFUSED, {"reason": SignalKind.REASON_FULL})
		SeatBook.Reply.OTHER_BUILD:
			told.emit(from, SignalKind.REFUSED, {"reason": SignalKind.REASON_BUILD})


func _open_link(from: String) -> void:
	var link: RtcLink = RtcLink.new(_settings)
	link.bundled.connect(_send_offer.bind(from))
	link.addresses_found.connect(_send_addresses.bind(from))
	_links[from] = link
	var connection: WebRTCPeerConnection = make_connection.call()
	var error: Error = link.open(_rtc, _seats.peer_of(from), connection, ice_servers)
	if error == OK:
		error = link.offer()
	if error != OK:
		push_warning("Could not start a link: %s" % error_string(error))
		_seats.free_seat(from)
		_drop(from)


func _send_offer(bundle: Dictionary, from: String) -> void:
	var data: Dictionary = bundle.duplicate()
	data["peer"] = _links[from].peer_id
	told.emit(from, SignalKind.OFFER, data)


func _send_addresses(more: Dictionary, from: String) -> void:
	told.emit(from, SignalKind.ICE, more)


## Ends a link that has not opened.
func _drop(from: String) -> void:
	if not _links.has(from):
		return
	var link: RtcLink = _links[from]
	_links.erase(from)
	link.close()
	if _rtc.has_peer(link.peer_id):
		_rtc.remove_peer(link.peer_id)


## Ends the link of someone who gave up just as it opened. The multiplayer
## peer notices when it is polled next.
func _disconnect(from: String) -> void:
	if _linked.has(from) and _rtc.has_peer(_linked[from]):
		_rtc.disconnect_peer(_linked[from])


func _on_linked(peer_id: int) -> void:
	for from: String in _links.keys():
		if _links[from].peer_id == peer_id:
			_links.erase(from)
			_linked[from] = peer_id
			_seats.finish(from)


func _on_unlinked(peer_id: int) -> void:
	for from: String in _linked.keys():
		if _linked[from] == peer_id:
			_linked.erase(from)
