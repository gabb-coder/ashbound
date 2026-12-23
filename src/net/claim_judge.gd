class_name ClaimJudge
extends RefCounted
## Host: rules on hit claims for Combat. It looks the weapon up in the
## host's own catalog, never trusting numbers a client sent, gathers the
## claim's context from lag compensation, spends the shooter's rate budget,
## judges it (HitValidator.judge), and turns down a hit that was fired while
## its shooter was down or had their hands full. Combat applies the damage of
## an accepted claim.

## Weapons the host will accept claims for, looked up by WeaponData.id. The
## host uses its own copy of the data, never numbers sent by a client.
const WEAPON_CATALOG: Array[WeaponData] = [preload("res://src/weapons/rifle.tres")]

var _weapons: Dictionary[StringName, WeaponData] = {}
var _rate_limiter: ClaimRateLimiter = ClaimRateLimiter.new()
var _lag_compensation: LagCompensation
var _player_health: PlayerHealth
var _hands: HandsRecord = HandsRecord.new()


func _init(lag_compensation: LagCompensation, player_health: PlayerHealth) -> void:
	_lag_compensation = lag_compensation
	_player_health = player_health
	_hands.listen()
	for weapon: WeaponData in WEAPON_CATALOG:
		_weapons[weapon.id] = weapon


## The host's own data for the weapon `weapon_id`; null for one it does not
## know.
func weapon(weapon_id: StringName) -> WeaponData:
	return _weapons.get(weapon_id)


## The ruling on `peer_id`'s claim that `shot` struck `target` (null if
## unknown) in `zone`. An accepted ruling names the hitbox the round met.
func judge(
	peer_id: int, target: Damageable, zone: StringName, shot: Shot
) -> HitValidator.Judgement:
	var context: ClaimContext = _lag_compensation.context_for(peer_id, target, zone, shot)
	context.limiter = _rate_limiter
	var judgement: HitValidator.Judgement = HitValidator.judge(context)
	var shooter: PlayerVitals = _player_health.get_vitals(peer_id)
	var accepted: bool = judgement.verdict == HitValidator.Verdict.ACCEPTED
	if accepted and shooter != null and not shooter.was_up_at(shot.fire_time):
		return HitValidator.Judgement.new(HitValidator.Verdict.SHOOTER_DOWN)
	if accepted and not _hands.were_free_at(peer_id, shot.fire_time):
		return HitValidator.Judgement.new(HitValidator.Verdict.HANDS_FULL)
	return judgement


## Forgets `peer_id`'s rate budget and what their hands were at.
func forget_peer(peer_id: int) -> void:
	_rate_limiter.forget(peer_id)
	_hands.forget_peer(peer_id)
