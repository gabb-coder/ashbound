class_name RoomLease
extends RefCounted
## A room's claim on its code, and how long it goes on looking for new
## players. Every look costs the signalling service a request, so an open
## room looks less often the longer nobody comes, and in the end stops.

## Upper bound for what counts as a sensible lifetime for a claim, s.
const LONGEST_LIFETIME: int = 7 * 24 * 3600

var code: String = ""
## Proves to the service that this host owns the room. Not to be shown.
var token: String = ""
## Servers that help a link find its way, for WebRTCPeerConnection. They come
## with the claim, and some stop working some hours after it.
var ice_servers: Array = []

var _settings: RoomSettings
var _until_renewal: float = INF
var _since_opened_or_left: float = 0.0
var _since_joined: float = 0.0
var _hidden_alone: float = 0.0


func _init(settings: RoomSettings) -> void:
	_settings = settings


## Takes the service's reply to asking for a code or renewing it. False when
## it holds none.
func take_grant(status: int, reply: Dictionary) -> bool:
	if not SignalClient.is_success(status):
		return false
	var room_code: String = str(reply.get("code", ""))
	var room_token: String = str(reply.get("token", ""))
	if not RoomCode.is_valid(room_code) or room_token.is_empty():
		return false
	code = room_code
	token = room_token
	ice_servers = reply.iceServers if reply.get("iceServers") is Array else []
	_until_renewal = _settings.renew_seconds
	if LinkBundle.is_whole(reply.get("lifetime"), 1, LONGEST_LIFETIME):
		_until_renewal = minf(_until_renewal, float(reply.lifetime) / 2.0)
	return true


## Starts the time without newcomers over: the room opened or reopened.
func open() -> void:
	_since_opened_or_left = 0.0
	_since_joined = 0.0
	_hidden_alone = 0.0


func player_joined() -> void:
	_since_joined = 0.0


func player_left() -> void:
	_since_opened_or_left = 0.0


## `is_hidden_alone`: the host is the only player, and its page is hidden.
func tick(delta: float, is_hidden_alone: bool) -> void:
	_until_renewal -= delta
	_since_opened_or_left += delta
	_since_joined += delta
	_hidden_alone = _hidden_alone + delta if is_hidden_alone else 0.0


func needs_renewal() -> bool:
	return _until_renewal <= 0.0


## A renewal is under way or failed; see needs_renewal() again after a while.
func put_off_renewal() -> void:
	_until_renewal = _settings.renew_retry_seconds


## Whether nobody has come for so long that the room should stop looking.
func is_over() -> bool:
	return (
		_since_joined >= _settings.close_seconds
		or _hidden_alone >= _settings.hidden_alone_seconds
	)


## Seconds between two looks for newcomers.
func poll_period(is_linking: bool, is_full: bool) -> float:
	if is_linking:
		return _settings.poll_seconds
	if is_full:
		return _settings.idle_poll_seconds
	if _since_opened_or_left < _settings.busy_seconds:
		return _settings.poll_seconds
	if _since_joined < _settings.drowsy_seconds:
		return _settings.idle_poll_seconds
	return _settings.drowsy_poll_seconds
