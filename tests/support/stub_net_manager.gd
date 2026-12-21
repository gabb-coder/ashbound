class_name StubNetManager
extends Node
## Test-only: stands in for /root/NetManager on a client copy run inside the
## test process (see client_copy_case.gd). It has the same RPCs, so what
## the host sends a joining peer (its world seed) lands somewhere, and does
## nothing with them.


@rpc("any_peer", "call_remote", "unreliable")
func _ask_time(_asked_at: float) -> void:
	pass


@rpc("authority", "call_remote", "unreliable")
func _tell_time(_asked_at: float, _host_time: float) -> void:
	pass


@rpc("authority", "call_remote", "reliable")
func _receive_world_seed(_world_seed: int) -> void:
	pass
