class_name StubCombat
extends Node
## Test-only: stands in for /root/Combat on a client copy run inside the test
## process (see client_copy_case.gd). It has the same RPCs, notes the health
## it is caught up on, and applies the host's damage results to the targets
## a test lists, or to its EnemySync for a spawn it holds; LagCompensation
## and MotionStream copies go under it.

## Target id to the health the host caught this peer up on.
var caught_up: Dictionary[int, float] = {}
## The client copy's own targets by id, which take the host's damage results
## here as Combat's do. A test lists them: they cannot register with this
## process's Combat, which holds the host's.
var targets: Dictionary[int, Damageable] = {}


@rpc("any_peer", "call_remote", "reliable")
func _submit_hit_claim(
	_target_id: int, _hit_zone: StringName, _origin: Vector3, _direction: Vector3,
	_fire_time: float, _weapon_id: StringName,
) -> void:
	pass


@rpc("authority", "call_local", "reliable")
func _apply_damage_result(
	target_id: int, amount: float, hit_zone: StringName, _attacker_peer_id: int,
	health_after: float, direction: Vector3,
) -> void:
	var target: Damageable = targets.get(target_id)
	var enemies: EnemySync = get_node_or_null(^"Enemies") as EnemySync
	if target != null:
		target.take_hit(amount, hit_zone, direction, health_after)
	elif enemies != null:
		enemies.hold_health(target_id, health_after)


@rpc("authority", "call_local", "reliable")
func _set_target_health(_target_id: int, _health: float) -> void:
	pass


@rpc("authority", "call_remote", "reliable")
func _catch_up_target_health(target_id: int, health: float) -> void:
	caught_up[target_id] = health
