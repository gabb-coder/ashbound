class_name FakePeerConnection
extends WebRTCPeerConnectionExtension
## Test-only: a WebRTC connection that a real WebRTCMultiplayerPeer accepts,
## since the desktop engine has none. It writes down what it is told, and
## the check decides which addresses it finds and when it connects.

const OFFER_SDP: String = "fake offer"
const ANSWER_SDP: String = "fake answer"

var state: WebRTCPeerConnection.ConnectionState = STATE_NEW
var gathering: WebRTCPeerConnection.GatheringState = GATHERING_STATE_GATHERING
var configuration: Dictionary = {}
## The options of each channel the multiplayer peer asked for.
var channels: Array[Dictionary] = []
## Those channels.
var made_channels: Array[FakeDataChannel] = []
var local: Array[String] = []
var remote: Array[String] = []
## Addresses of the other side, as added; each has to come after `remote`.
var added: Array[String] = []
var added_too_early: int = 0


## The browser found an address this side can be reached at.
func find_address(address: String, media: String = "0", index: int = 0) -> void:
	ice_candidate_created.emit(media, index, address)


## The other side closed its end. The connection itself lives on for a while.
func close_channels() -> void:
	for channel: FakeDataChannel in made_channels:
		channel.state = WebRTCDataChannel.STATE_CLOSED


func _get_connection_state() -> int:
	return state


func _get_gathering_state() -> int:
	return gathering


func _get_signaling_state() -> int:
	return SIGNALING_STATE_STABLE


func _initialize(new_configuration: Dictionary) -> int:
	configuration = new_configuration
	return OK


func _create_data_channel(_label: String, options: Dictionary) -> WebRTCDataChannel:
	channels.append(options)
	made_channels.append(FakeDataChannel.new())
	return made_channels.back()


func _create_offer() -> int:
	session_description_created.emit("offer", OFFER_SDP)
	return OK


func _set_remote_description(type: String, sdp: String) -> int:
	remote.append("%s: %s" % [type, sdp])
	if type == "offer":
		session_description_created.emit("answer", ANSWER_SDP)
	return OK


func _set_local_description(type: String, sdp: String) -> int:
	local.append("%s: %s" % [type, sdp])
	return OK


func _add_ice_candidate(_media: String, _index: int, address: String) -> int:
	if remote.is_empty():
		added_too_early += 1
	added.append(address)
	return OK


func _poll() -> int:
	return OK


func _close() -> void:
	state = STATE_CLOSED
