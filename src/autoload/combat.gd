extends Node
## Host-authoritative damage.
##
## Every peer flies every round (see RoundSimulator). The peer that fired one
## and sees it strike a hitbox sends a claim to the host. The host flies the
## same round through its own world, works out the damage, and tells every
## peer the result. Health never changes any other way.

## Host only: a claim was refused. For tests, logging and cheat detection.
signal claim_rejected(peer_id: int, verdict: HitValidator.Verdict)

## Weapons the host will accept claims for, looked up by WeaponData.id. The
## host uses its own copy of the data, never numbers sent by a client.
const WEAPON_CATALOG: Array[WeaponData] = [preload("res://src/weapons/rifle.tres")]

## Flies the rounds of every weapon in the scene.
var rounds: RoundSimulator
## Draws what those rounds do to the surfaces they strike.
var impacts: ImpactEffects

var _targets: Dictionary[int, Damageable] = {}
var _weapons: Dictionary[StringName, WeaponData] = {}
var _rate_limiter: ClaimRateLimiter = ClaimRateLimiter.new()


func _ready() -> void:
	for weapon: WeaponData in WEAPON_CATALOG:
		_weapons[weapon.id] = weapon
	rounds = RoundSimulator.new()
	rounds.name = "Rounds"
	add_child(rounds)
	impacts = ImpactEffects.new()
	impacts.name = "Impacts"
	add_child(impacts)
	rounds.round_landed.connect(_on_round_landed)
	EventBus.player_joined.connect(_on_player_joined)
	EventBus.player_left.connect(forget_peer)
	EventBus.session_ended.connect(rounds.clear.unbind(1))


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


## Called by the peer that fired `shot` when it saw the round strike
## `hitbox`.
func claim_hit(hitbox: Hitbox, shot: Shot) -> void:
	var target_id: int = hitbox.damageable.target_id
	if NetManager.is_host():
		_process_claim(
			NetManager.local_peer_id(),
			target_id,
			hitbox.zone,
			shot.origin,
			shot.direction,
			shot.fire_time,
			shot.weapon.id,
		)
	elif NetManager.is_connected_to_host():
		_submit_hit_claim.rpc_id(
			NetManager.HOST_PEER_ID,
			target_id,
			hitbox.zone,
			shot.origin,
			shot.direction,
			shot.fire_time,
			shot.weapon.id,
		)


## Host only. Applies damage and tells every peer.
## `direction` is the way the blow was going, for how the target reacts.
func damage_target(
	target_id: int,
	amount: float,
	hit_zone: StringName,
	attacker_peer_id: int,
	direction: Vector3 = Vector3.ZERO,
) -> void:
	var target: Damageable = get_target(target_id)
	if not NetManager.is_host() or target == null or not target.is_alive():
		return
	var health_after: float = maxf(target.health - amount, 0.0)
	_apply_damage_result.rpc(
		target_id, amount, hit_zone, attacker_peer_id, health_after, direction
	)


## Host only. Returns a target to full health on every peer.
func restore_target(target_id: int) -> void:
	var target: Damageable = get_target(target_id)
	if NetManager.is_host() and target != null:
		_set_target_health.rpc(target_id, target.max_health)


func forget_peer(peer_id: int) -> void:
	_rate_limiter.forget(peer_id)


## The round the claim is for: `origin` is a canonical world position,
## `direction` a unit vector and `fire_time` seconds on the session clock.
@rpc("any_peer", "call_remote", "reliable")
func _submit_hit_claim(
	target_id: int,
	hit_zone: StringName,
	origin: Vector3,
	direction: Vector3,
	fire_time: float,
	weapon_id: StringName,
) -> void:
	if NetManager.is_host():
		var sender: int = multiplayer.get_remote_sender_id()
		_process_claim(sender, target_id, hit_zone, origin, direction, fire_time, weapon_id)


@rpc("authority", "call_local", "reliable")
func _apply_damage_result(
	target_id: int,
	amount: float,
	hit_zone: StringName,
	attacker_peer_id: int,
	health_after: float,
	direction: Vector3,
) -> void:
	var target: Damageable = get_target(target_id)
	if target == null:
		return
	target.take_hit(amount, hit_zone, direction, health_after)
	EventBus.damage_dealt.emit(target_id, amount, hit_zone, attacker_peer_id)
	if not target.is_alive():
		EventBus.enemy_killed.emit(target_id, attacker_peer_id, target.get_world_position())


@rpc("authority", "call_local", "reliable")
func _set_target_health(target_id: int, health: float) -> void:
	var target: Damageable = get_target(target_id)
	if target != null:
		target.set_health(health)


## What a target's health already was when this peer joined.
@rpc("authority", "call_remote", "reliable")
func _catch_up_target_health(target_id: int, health: float) -> void:
	var target: Damageable = get_target(target_id)
	if target != null:
		target.catch_up(health)


func _process_claim(
	peer_id: int,
	target_id: int,
	hit_zone: StringName,
	origin: Vector3,
	direction: Vector3,
	fire_time: float,
	weapon_id: StringName,
) -> void:
	var weapon: WeaponData = _weapons.get(weapon_id)
	var target: Damageable = get_target(target_id)
	var shot: Shot = Shot.create(origin, direction, fire_time, weapon, peer_id)
	var verdict: HitValidator.Verdict = _judge(target, hit_zone, shot)
	if verdict != HitValidator.Verdict.ACCEPTED:
		claim_rejected.emit(peer_id, verdict)
		return
	var multiplier: float = target.get_hitboxes(hit_zone)[0].damage_multiplier
	damage_target(target_id, weapon.damage * multiplier, hit_zone, peer_id, direction)


func _judge(target: Damageable, hit_zone: StringName, shot: Shot) -> HitValidator.Verdict:
	if shot.weapon == null:
		return HitValidator.Verdict.UNKNOWN_WEAPON
	if target == null:
		return HitValidator.Verdict.UNKNOWN_TARGET
	if not target.is_alive():
		return HitValidator.Verdict.TARGET_DEAD
	var hitboxes: Array[Hitbox] = target.get_hitboxes(hit_zone)
	if hitboxes.is_empty():
		return HitValidator.Verdict.UNKNOWN_ZONE
	if not GameState.has_player_position(shot.shooter_peer_id):
		return HitValidator.Verdict.UNKNOWN_SHOOTER
	if not Shot.is_plausible(shot.origin, shot.direction, shot.fire_time):
		return HitValidator.Verdict.BAD_VECTOR
	var shooter_position: Vector3 = GameState.get_player_position(shot.shooter_peer_id)
	if shot.origin.distance_to(shooter_position) > HitValidator.ORIGIN_TOLERANCE:
		return HitValidator.Verdict.ORIGIN_MISMATCH
	var since_fired: float = NetManager.session_time() - shot.fire_time
	if not HitValidator.is_fire_time_plausible(since_fired):
		return HitValidator.Verdict.BAD_TIME
	var per_shot: float = shot.weapon.seconds_per_shot()
	if not _rate_limiter.allow(shot.shooter_peer_id, per_shot, shot.fire_time):
		return HitValidator.Verdict.TOO_FAST

	# A zone can have several hitboxes (two arms); any one of them will do.
	var verdict: HitValidator.Verdict = HitValidator.Verdict.UNKNOWN_ZONE
	var local_origin: Vector3 = WorldOrigin.to_local(shot.origin)
	for hitbox: Hitbox in hitboxes:
		verdict = HitValidator.validate(
			hitbox, local_origin, shot.direction, shot.weapon, since_fired
		)
		if verdict == HitValidator.Verdict.ACCEPTED:
			break
	return verdict


## Every landing is drawn; one of this peer's own on a hitbox is also
## claimed from the host.
func _on_round_landed(shot: Shot, hit: HitscanResult, velocity: Vector3, owned: bool) -> void:
	impacts.show_impact(hit, velocity, shot.weapon)
	var hitbox: Hitbox = hit.collider as Hitbox
	if owned and hitbox != null:
		claim_hit(hitbox, shot)


## Brings a late joiner up to date with every target's current health.
func _on_player_joined(peer_id: int) -> void:
	if not NetManager.is_host() or peer_id == NetManager.local_peer_id():
		return
	for target_id: int in _targets:
		_catch_up_target_health.rpc_id(peer_id, target_id, _targets[target_id].health)
