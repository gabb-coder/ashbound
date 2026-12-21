extends GutTest
## PlayerHealth on a peer whose link to the session has just gone (the host
## left, and the roster is emptying before the session ends): it is not the
## host, and it never asks its multiplayer peer for its id, which an ENet
## peer that is no longer active answers with an error (net_smoke and
## lobby_smoke fail on it). The peer here only answers what it is asked and
## counts the times it is asked for its id.

const HOST_ID: int = 1
const LEAVER: int = 5


class ScriptedPeer:
	extends MultiplayerPeerExtension

	var status: MultiplayerPeer.ConnectionStatus = MultiplayerPeer.CONNECTION_CONNECTED
	var unique_id: int = HOST_ID
	var ids_asked: int = 0

	func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
		return status

	func _get_unique_id() -> int:
		ids_asked += 1
		return unique_id

	func _is_server() -> bool:
		return unique_id == HOST_ID

	func _get_available_packet_count() -> int:
		return 0

	func _get_packet_script() -> PackedByteArray:
		return PackedByteArray()

	func _put_packet_script(_buffer: PackedByteArray) -> Error:
		return OK

	func _get_max_packet_size() -> int:
		return 1 << 16

	func _get_packet_peer() -> int:
		return HOST_ID

	func _get_packet_mode() -> MultiplayerPeer.TransferMode:
		return MultiplayerPeer.TRANSFER_MODE_RELIABLE

	func _get_packet_channel() -> int:
		return 0

	func _get_transfer_channel() -> int:
		return 0

	func _set_transfer_channel(_channel: int) -> void:
		pass

	func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
		return MultiplayerPeer.TRANSFER_MODE_RELIABLE

	func _set_transfer_mode(_mode: MultiplayerPeer.TransferMode) -> void:
		pass

	func _set_target_peer(_peer: int) -> void:
		pass

	func _is_server_relay_supported() -> bool:
		return false

	func _is_refusing_new_connections() -> bool:
		return false

	func _set_refuse_new_connections(_enable: bool) -> void:
		pass

	func _poll() -> void:
		pass

	func _close() -> void:
		status = MultiplayerPeer.CONNECTION_DISCONNECTED

	func _disconnect_peer(_peer: int, _force: bool) -> void:
		pass


var _holder: Node


func after_each() -> void:
	if _holder != null:
		get_tree().set_multiplayer(null, _holder.get_path())
	_holder = null


## A PlayerHealth under its own multiplayer API, on `peer`.
func _copy_on(peer: ScriptedPeer) -> PlayerHealth:
	_holder = Node.new()
	add_child_autofree(_holder)
	var api: SceneMultiplayer = SceneMultiplayer.new()
	api.multiplayer_peer = peer
	get_tree().set_multiplayer(api, _holder.get_path())
	var copy: PlayerHealth = PlayerHealth.new()
	copy.set_physics_process(false)
	_holder.add_child(copy)
	return copy


func test_a_live_link_with_the_host_id_is_the_host() -> void:
	var peer: ScriptedPeer = ScriptedPeer.new()
	var copy: PlayerHealth = _copy_on(peer)
	assert_true(copy._is_host())
	peer.unique_id = LEAVER
	assert_false(copy._is_host(), "a client is not")


func test_a_peer_whose_link_has_gone_is_not_the_host_and_never_asks_its_id() -> void:
	var peer: ScriptedPeer = ScriptedPeer.new()
	var copy: PlayerHealth = _copy_on(peer)
	peer.status = MultiplayerPeer.CONNECTION_DISCONNECTED
	peer.ids_asked = 0
	assert_false(copy._is_host())
	copy._on_player_left(LEAVER)
	copy.advance(NetManager.session_time())
	copy.request_revive(LEAVER, true)
	assert_eq(peer.ids_asked, 0, "the id of a peer that has gone is never asked")
