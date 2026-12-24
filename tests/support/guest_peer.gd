class_name GuestPeer
extends MultiplayerPeerExtension
## The link of a guest to a host that never says anything: for what a guest
## sees that is decided by who it is. What the host would have told it, the
## test tells it by hand.

const OWN_ID: int = 7


func _get_unique_id() -> int:
	return OWN_ID


func _is_server() -> bool:
	return false


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return MultiplayerPeer.CONNECTION_CONNECTED


func _poll() -> void:
	pass


func _close() -> void:
	pass


func _get_available_packet_count() -> int:
	return 0


func _put_packet_script(_buffer: PackedByteArray) -> Error:
	return OK


func _get_max_packet_size() -> int:
	return 1 << 16


func _set_target_peer(_peer_id: int) -> void:
	pass


func _set_transfer_mode(_mode: MultiplayerPeer.TransferMode) -> void:
	pass


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _set_transfer_channel(_channel: int) -> void:
	pass


func _get_transfer_channel() -> int:
	return 0


func _is_server_relay_supported() -> bool:
	return false


func _set_refuse_new_connections(_enable: bool) -> void:
	pass


func _is_refusing_new_connections() -> bool:
	return false
