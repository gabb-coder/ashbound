class_name RoomCase
extends GutTest
## Shared set-up for checks of rooms: the signalling service is played by
## the check, and connections are fakes.

const CODE: String = "ABC234"
const TOKEN: String = "ABC234.99.proof"
const BUILD: String = "dev"
const ANNA: String = "g-anna"
const BEN: String = "g-ben"
const ICE_SERVERS: Array = [{"urls": ["stun:stun.example"]}]

var settings: RoomSettings
var pulls: FakeSignalClient
var sends: FakeSignalClient
var farewells: FakeSignalClient
var mailbox: RoomMailbox
## Every connection made, in order.
var connections: Array[FakePeerConnection] = []

var _message_count: int = 0


func before_each() -> void:
	settings = (load("res://src/net/rooms/default_rooms.tres") as RoomSettings).duplicate()
	connections.clear()
	GameState.reset()
	pulls = FakeSignalClient.new()
	sends = FakeSignalClient.new()
	farewells = FakeSignalClient.new()
	mailbox = RoomMailbox.new()
	mailbox.settings = settings
	mailbox.pulls = pulls
	mailbox.sends = sends
	mailbox.farewells = farewells


func after_each() -> void:
	NetManager.leave_game()
	GameState.reset()
	for node: Node in [pulls, sends, farewells, mailbox]:
		if is_instance_valid(node) and not node.is_inside_tree():
			node.free()


func make_connection() -> WebRTCPeerConnection:
	var connection: FakePeerConnection = FakePeerConnection.new()
	connections.append(connection)
	return connection


func message(
	from: String, kind: String, data: Dictionary = {}, age: float = 0.0
) -> SignalInbox.Message:
	var made: SignalInbox.Message = SignalInbox.Message.new()
	made.from = from
	made.kind = kind
	made.data = data
	made.age = age
	return made


func hello(from: String, age: float = 0.0, build: String = BUILD) -> SignalInbox.Message:
	return message(from, SignalKind.HELLO, {"build": build}, age)


## One message as the service lists it in the reply to a pull.
func listed(from: String, kind: String, data: Dictionary = {}, age: float = 0.0) -> Dictionary:
	_message_count += 1
	return {
		"id": "m%d" % _message_count, "ack": "a%d" % _message_count,
		"from": from, "kind": kind, "data": data, "age": age,
	}


func bundle(sdp: String, addresses: Array[String] = []) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for address: String in addresses:
		# JSON hands every number over as a float.
		candidates.append({"media": "0", "index": 0.0, "name": address})
	return LinkBundle.pack(sdp, candidates)


func offer(peer_id: int, addresses: Array[String] = []) -> Dictionary:
	var data: Dictionary = bundle(FakePeerConnection.OFFER_SDP, addresses)
	data["peer"] = float(peer_id)
	return data


func grant(code: String = CODE, token: String = TOKEN) -> Dictionary:
	return {"code": code, "token": token, "lifetime": 10800.0, "iceServers": ICE_SERVERS}


func addresses_in(data: Dictionary) -> Array[String]:
	var addresses: Array[String] = []
	for candidate: Dictionary in data.candidates:
		addresses.append(candidate.name)
	return addresses
