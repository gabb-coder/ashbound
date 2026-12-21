class_name StubCombat
extends Node
## Test-only: stands in for /root/Combat on a client copy run inside the test
## process (see client_copy_case.gd). It has the same RPCs and notes the
## health it is caught up on; LagCompensation and MotionStream copies go
## under it.

## Target id to the health the host caught this peer up on.
var caught_up: Dictionary[int, float] = {}


@rpc("any_peer", "call_remote", "reliable")
func _submit_hit_claim(
	_target_id: int, _hit_zone: StringName, _origin: Vector3, _direction: Vector3,
	_fire_time: float, _weapon_id: StringName,
) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func _apply_damage_result(
	_target_id: int, _amount: float, _hit_zone: StringName, _attacker_peer_id: int,
	_health_after: float, _direction: Vector3,
) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func _set_target_health(_target_id: int, _health: float) -> void:
	pass


@rpc("authority", "call_remote", "reliable")
func _catch_up_target_health(target_id: int, health: float) -> void:
	caught_up[target_id] = health
