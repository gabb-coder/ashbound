class_name RtcLink
extends RefCounted
## Opens one direct connection to another player's page. It makes this
## side's half (LinkBundle) and takes the other's; whoever owns it carries
## them across, by way of the signalling service.
##
## Addresses to be reached at keep turning up for a while. The first go with
## the bundle, and the rest follow as they are found: behind a home router
## the late ones are the ones that work.

## This side's half is ready to send.
signal bundled(bundle: Dictionary)
## More addresses turned up after that: {"candidates": [...]}.
signal addresses_found(more: Dictionary)

var peer_id: int = 0
## Seconds since open().
var age: float = 0.0

var _settings: RoomSettings
var _connection: WebRTCPeerConnection
var _sdp: String = ""
var _candidates: Array[Dictionary] = []
## How many of `_candidates` have been handed on.
var _sent: int = 0
var _is_bundled: bool = false
var _since_sent: float = 0.0
var _has_remote: bool = false
## The other side's addresses that came before its description, and all that
## were taken, so that a repeated message adds nothing.
var _early: Array[Dictionary] = []
var _known: Dictionary[String, bool] = {}


func _init(settings: RoomSettings) -> void:
	_settings = settings


## Starts linking `rtc` to the peer that has or will have id `other_id`,
## over `connection`, which must be new.
func open(
	rtc: WebRTCMultiplayerPeer, other_id: int, connection: WebRTCPeerConnection, ice_servers: Array
) -> Error:
	peer_id = other_id
	_connection = connection
	var error: Error = connection.initialize({"iceServers": ice_servers})
	if error != OK:
		return error
	connection.session_description_created.connect(_on_description_created)
	connection.ice_candidate_created.connect(_on_candidate_created)
	return rtc.add_peer(connection, other_id, _settings.unreliable_lifetime_ms)


func offer() -> Error:
	return _connection.create_offer()


## Gives the connection up. Letting go of it is not enough: the browser would
## finish linking, and the other side would find someone who is not there.
func close() -> void:
	if _connection != null:
		_connection.close()


## Takes the other side's half, `type` "offer" or "answer". An offer makes
## this side answer. Repeats only add addresses, and have all of this side's
## sent again: some may have been lost if the link is slow to open.
func accept(type: String, bundle: Dictionary) -> void:
	if not LinkBundle.is_valid(bundle, _settings):
		push_warning("Ignored a malformed %s" % type)
		return
	if _has_remote:
		_sent = 0
	else:
		_has_remote = true
		var error: Error = _connection.set_remote_description(type, bundle.sdp)
		if error != OK:
			push_warning("The browser refused an %s: %s" % [type, error_string(error)])
		_add_all(_early)
		_early.clear()
	take_addresses(bundle)


## Takes more of the other side's addresses, whenever they come.
func take_addresses(more: Dictionary) -> void:
	if not LinkBundle.are_candidates(more, _settings):
		push_warning("Ignored a malformed list of addresses")
		return
	var fresh: Array[Dictionary] = []
	for candidate: Dictionary in more.candidates:
		var key: String = "%s %d %s" % [candidate.media, candidate.index, candidate.name]
		if not _known.has(key) and _known.size() < _settings.max_candidates_per_link:
			_known[key] = true
			fresh.append(candidate)
	if _has_remote:
		_add_all(fresh)
	else:
		_early.append_array(fresh)


## This side's half, with every address found so far that fits; empty until
## it is ready.
func bundle() -> Dictionary:
	if not _is_bundled:
		return {}
	return LinkBundle.pack(_sdp, _candidates.slice(0, _settings.max_candidates))


func tick(delta: float) -> void:
	age += delta
	if _sdp.is_empty():
		return
	_since_sent += delta
	if not _is_bundled:
		if _since_sent >= _settings.gather_seconds or _has_gathered_all():
			_is_bundled = true
			_mark_sent()
			bundled.emit(bundle())
	elif _sent < _candidates.size():
		if _since_sent >= _settings.late_address_seconds or _has_gathered_all():
			var more: Array[Dictionary] = _candidates.slice(_sent, _sent + _settings.max_candidates)
			_mark_sent()
			addresses_found.emit({"candidates": more})


func _mark_sent() -> void:
	_sent = mini(_sent + _settings.max_candidates, _candidates.size())
	_since_sent = 0.0


func _has_gathered_all() -> bool:
	return (
		_connection.get_gathering_state() == WebRTCPeerConnection.GATHERING_STATE_COMPLETE
	)


func _add_all(candidates: Array[Dictionary]) -> void:
	for candidate: Dictionary in candidates:
		_connection.add_ice_candidate(candidate.media, int(candidate.index), candidate.name)


func _on_description_created(type: String, sdp: String) -> void:
	_sdp = sdp
	_connection.set_local_description(type, sdp)


func _on_candidate_created(media: String, index: int, address: String) -> void:
	var candidate: Dictionary = LinkBundle.candidate(media, index, address)
	# Some browsers mark the end of the list with an empty one.
	if LinkBundle.is_candidate(candidate) and _candidates.size() < _settings.max_candidates_per_link:
		_candidates.append(candidate)
