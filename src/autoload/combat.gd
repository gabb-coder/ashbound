extends Node
## Host-authoritative damage.
##
## A peer that sees its shot strike a hitbox sends a claim to the host. The
## host checks the claim against its own world, works out the damage, and
## tells every peer the result. Health never changes any other way.

## Host only: a claim was refused. For tests, logging and cheat detection.
signal claim_rejected(peer_id: int, verdict: HitValidator.Verdict)

## Weapons the host will accept claims for, looked up by WeaponData.id. The
## host uses its own copy of the data, never numbers sent by a client.
const WEAPON_CATALOG: Array[WeaponData] = [preload("res://src/weapons/rifle.tres")]
const MILLISECONDS_PER_SECOND: float = 1000.0

var _targets: Dictionary[int, Damageable] = {}
var _weapons: Dictionary[StringName, WeaponData] = {}
var _rate_limiter: ClaimRateLimiter = ClaimRateLimiter.new()


func _ready() -> void:
	for weapon: WeaponData in WEAPON_CATALOG:
		_weapons[weapon.id] = weapon
	EventBus.player_joined.connect(_on_player_joined)
	EventBus.player_left.connect(forget_peer)


func register_target(target: Damageable) -> void:
	if _targets.has(target.target_id) and _targets[target.target_id] != target:
		push_error("Duplicate target id %d at %s" % [target.target_id, target.get_path()])
		return
	_targets[target.target_id] = target


func unregister_target(target: Damageable) -> void:
	if _targets.get(target.target_id) == target:
		_targets.erase(target.target_id)


func get_target(target_id: int) -> Damageable:
	return _targets.get(target_id)


## Called by the peer that fired when its shot struck a hitbox.
func claim_hit(hitbox: Hitbox, shot: HitscanResult, weapon: WeaponData) -> void:
	var target_id: int = hitbox.damageable.target_id
	var origin: Vector3 = WorldOrigin.to_world(shot.origin)
	if NetManager.is_host():
		_process_claim(
			NetManager.local_peer_id(), target_id, hitbox.zone, origin, shot.direction, weapon.id
		)
	elif NetManager.is_connected_to_host():
		_submit_hit_claim.rpc_id(
			NetManager.HOST_PEER_ID, target_id, hitbox.zone, origin, shot.direction, weapon.id
		)


## Host only. Applies damage and tells every peer.
func damage_target(
	target_id: int, amount: float, hit_zone: StringName, attacker_peer_id: int
) -> void:
	var target: Damageable = get_target(target_id)
	if not NetManager.is_host() or target == null or not target.is_alive():
		return
	var health_after: float = maxf(target.health - amount, 0.0)
	_apply_damage_result.rpc(target_id, amount, hit_zone, attacker_peer_id, health_after)


## Host only. Returns a target to full health on every peer.
func restore_target(target_id: int) -> void:
	var target: Damageable = get_target(target_id)
	if NetManager.is_host() and target != null:
		_set_target_health.rpc(target_id, target.max_health)


func forget_peer(peer_id: int) -> void:
	_rate_limiter.forget(peer_id)


## `origin` is a canonical world position; `direction` is a unit vector.
@rpc("any_peer", "call_remote", "reliable")
func _submit_hit_claim(
	target_id: int, hit_zone: StringName, origin: Vector3, direction: Vector3, weapon_id: StringName
) -> void:
	if NetManager.is_host():
		_process_claim(
			multiplayer.get_remote_sender_id(), target_id, hit_zone, origin, direction, weapon_id
		)


@rpc("authority", "call_local", "reliable")
func _apply_damage_result(
	target_id: int, amount: float, hit_zone: StringName, attacker_peer_id: int, health_after: float
) -> void:
	var target: Damageable = get_target(target_id)
	if target == null:
		return
	target.set_health(health_after)
	EventBus.damage_dealt.emit(target_id, amount, hit_zone, attacker_peer_id)
	if not target.is_alive():
		EventBus.enemy_killed.emit(target_id, attacker_peer_id, target.get_world_position())


@rpc("authority", "call_local", "reliable")
func _set_target_health(target_id: int, health: float) -> void:
	var target: Damageable = get_target(target_id)
	if target != null:
		target.set_health(health)


func _process_claim(
	peer_id: int,
	target_id: int,
	hit_zone: StringName,
	origin: Vector3,
	direction: Vector3,
	weapon_id: StringName,
) -> void:
	var weapon: WeaponData = _weapons.get(weapon_id)
	var target: Damageable = get_target(target_id)
	var verdict: HitValidator.Verdict = _judge(peer_id, target, hit_zone, origin, direction, weapon)
	if verdict != HitValidator.Verdict.ACCEPTED:
		claim_rejected.emit(peer_id, verdict)
		return
	var multiplier: float = target.get_hitboxes(hit_zone)[0].damage_multiplier
	damage_target(target_id, weapon.damage * multiplier, hit_zone, peer_id)


func _judge(
	peer_id: int,
	target: Damageable,
	hit_zone: StringName,
	origin: Vector3,
	direction: Vector3,
	weapon: WeaponData,
) -> HitValidator.Verdict:
	if weapon == null:
		return HitValidator.Verdict.UNKNOWN_WEAPON
	if target == null:
		return HitValidator.Verdict.UNKNOWN_TARGET
	if not target.is_alive():
		return HitValidator.Verdict.TARGET_DEAD
	var hitboxes: Array[Hitbox] = target.get_hitboxes(hit_zone)
	if hitboxes.is_empty():
		return HitValidator.Verdict.UNKNOWN_ZONE
	if not GameState.has_player_position(peer_id):
		return HitValidator.Verdict.UNKNOWN_SHOOTER
	var shooter_position: Vector3 = GameState.get_player_position(peer_id)
	if origin.distance_to(shooter_position) > HitValidator.ORIGIN_TOLERANCE:
		return HitValidator.Verdict.ORIGIN_MISMATCH
	var now: float = Time.get_ticks_msec() / MILLISECONDS_PER_SECOND
	if not _rate_limiter.allow(peer_id, weapon.seconds_per_shot(), now):
		return HitValidator.Verdict.TOO_FAST

	# A zone can have several hitboxes (two arms); any one of them will do.
	var verdict: HitValidator.Verdict = HitValidator.Verdict.UNKNOWN_ZONE
	var local_origin: Vector3 = WorldOrigin.to_local(origin)
	for hitbox: Hitbox in hitboxes:
		verdict = HitValidator.validate(hitbox, local_origin, direction, weapon)
		if verdict == HitValidator.Verdict.ACCEPTED:
			break
	return verdict


## Brings a late joiner up to date with every target's current health.
func _on_player_joined(peer_id: int) -> void:
	if not NetManager.is_host() or peer_id == NetManager.local_peer_id():
		return
	for target_id: int in _targets:
		_set_target_health.rpc_id(peer_id, target_id, _targets[target_id].health)
