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

## Stamps every physics tick and remembers where movers and players were, so
## claims are judged where the shooter saw the target. Runs first each tick.
var lag_compensation: LagCompensation
## Carries host-driven movers to clients. Runs second each tick.
var motion: MotionStream
## Flies the rounds of every weapon in the scene.
var rounds: RoundSimulator
## Draws what those rounds do to the surfaces they strike.
var impacts: ImpactEffects
## Every player's health and condition, decided by the host. Runs fifth.
var player_health: PlayerHealth

var _targets: Dictionary[int, Damageable] = {}
var _weapons: Dictionary[StringName, WeaponData] = {}
var _rate_limiter: ClaimRateLimiter = ClaimRateLimiter.new()


## Made here, not in _ready: a scene loaded at startup enters the tree before
## any autoload is ready, and the movers in it register here as they enter.
func _init() -> void:
	# Ahead of the children's own, so a joiner hears of targets first.
	EventBus.player_joined.connect(_on_player_joined)
	EventBus.player_left.connect(forget_peer)
	# Children run their physics in this order, before any scene node.
	lag_compensation = LagCompensation.new()
	lag_compensation.name = "LagCompensation"
	add_child(lag_compensation)
	motion = MotionStream.new()
	motion.name = "Motion"
	motion.lag_compensation = lag_compensation
	add_child(motion)
	rounds = RoundSimulator.new()
	rounds.name = "Rounds"
	add_child(rounds)
	impacts = ImpactEffects.new()
	impacts.name = "Impacts"
	add_child(impacts)
	player_health = PlayerHealth.new()
	player_health.name = "PlayerHealth"
	add_child(player_health)


func _ready() -> void:
	for weapon: WeaponData in WEAPON_CATALOG:
		_weapons[weapon.id] = weapon
	rounds.round_landed.connect(_on_round_landed)
	EventBus.session_ended.connect(rounds.clear.unbind(1))
	EventBus.session_ended.connect(lag_compensation.clear.unbind(1))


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
			NetManager.local_peer_id(), target_id, hitbox.zone, shot.origin, shot.direction,
			shot.fire_time, shot.weapon.id,
		)
	elif NetManager.is_connected_to_host():
		_submit_hit_claim.rpc_id(
			NetManager.HOST_PEER_ID, target_id, hitbox.zone, shot.origin, shot.direction,
			shot.fire_time, shot.weapon.id,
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
	lag_compensation.forget_peer(peer_id)
	motion.forget_peer(peer_id)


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
	var sender: int = multiplayer.get_remote_sender_id()
	if NetManager.is_host():
		var claim: Callable = _process_claim.bind(
			sender, target_id, hit_zone, origin, direction, fire_time, weapon_id
		)
		NetManager.links.deliver(sender, claim, true)


@rpc("authority", "call_local", "reliable")
func _apply_damage_result(
	target_id: int,
	amount: float,
	hit_zone: StringName,
	attacker_peer_id: int,
	health_after: float,
	direction: Vector3,
) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	var result: Callable = _take_damage_result.bind(
		target_id, amount, hit_zone, attacker_peer_id, health_after, direction
	)
	NetManager.links.deliver(sender, result, true)


func _take_damage_result(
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
	var sender: int = multiplayer.get_remote_sender_id()
	NetManager.links.deliver(sender, _take_target_health.bind(target_id, health, false), true)


## What a target's health already was when this peer joined.
@rpc("authority", "call_remote", "reliable")
func _catch_up_target_health(target_id: int, health: float) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	NetManager.links.deliver(sender, _take_target_health.bind(target_id, health, true), true)


## `caught_up`: learnt on joining late, so nothing dies or revives for it.
func _take_target_health(target_id: int, health: float, caught_up: bool) -> void:
	var target: Damageable = get_target(target_id)
	if target != null and caught_up:
		target.catch_up(health)
	elif target != null:
		target.set_health(health)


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
	var context: ClaimContext = lag_compensation.context_for(peer_id, target, hit_zone, shot)
	context.limiter = _rate_limiter
	var judgement: HitValidator.Judgement = HitValidator.judge(context)
	var verdict: HitValidator.Verdict = judgement.verdict
	var shooter: PlayerVitals = player_health.get_vitals(peer_id)
	if verdict == HitValidator.Verdict.ACCEPTED and shooter != null:
		verdict = verdict if shooter.was_up_at(fire_time) else HitValidator.Verdict.SHOOTER_DOWN
	if verdict != HitValidator.Verdict.ACCEPTED:
		claim_rejected.emit(peer_id, verdict)
		return
	# The hitbox the round met, not just any of the claimed zone's.
	var multiplier: float = judgement.hitbox.damage_multiplier
	damage_target(target_id, weapon.damage * multiplier, hit_zone, peer_id, direction)


## Every landing is drawn; one of this peer's own on a hitbox is also
## claimed from the host.
func _on_round_landed(shot: Shot, hit: HitscanResult, velocity: Vector3, owned: bool) -> void:
	impacts.show_impact(hit, velocity, shot.weapon)
	var hitbox: Hitbox = hit.collider as Hitbox
	if owned and hitbox != null:
		claim_hit(hitbox, shot)


## Brings a late joiner up to date with every target's current health.
## Targets whose spawn record carries their health are left out. The roster
## can name a peer just before or after its connection exists.
func _on_player_joined(peer_id: int) -> void:
	if not NetManager.is_host() or peer_id == NetManager.local_peer_id():
		return
	if not multiplayer.get_peers().has(peer_id):
		return
	for target_id: int in _targets:
		var target: Damageable = _targets[target_id]
		if target.catch_up_on_join:
			_catch_up_target_health.rpc_id(peer_id, target_id, target.health)
