class_name FakeDataChannel
extends WebRTCDataChannelExtension
## Test-only: a data channel that carries nothing, and is open until the
## check closes it.

var state: WebRTCDataChannel.ChannelState = STATE_OPEN


func _poll() -> int:
	return OK


func _close() -> void:
	pass


func _get_ready_state() -> int:
	return state


func _get_available_packet_count() -> int:
	return 0


func _get_max_packet_size() -> int:
	return 0


func _set_write_mode(_mode: int) -> void:
	pass


func _get_write_mode() -> int:
	return WebRTCDataChannel.WRITE_MODE_BINARY


func _was_string_packet() -> bool:
	return false
