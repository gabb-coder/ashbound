extends RefCounted
## For lagcomp_smoke.gd, on the host: logs every hit claim as the host judges
## it. Each line has the verdict, whether the target was rewound, the pose
## age used and how old the claim was by then; an accepted rewound claim
## also has what judging it where the target stood at that moment would
## have said (how every claim was judged before targets were rewound). It
## also logs a departed peer's pose ages and trail once Combat forgets them.
##
## A client's claims are seen through a ClaimTap put in place of
## NetManager.links: NetLinks, with a look at each claim on its way through,
## so it is logged when it is judged, after any conditioning delay. The
## host's own claims are judged as soon as its rounds land.

## No verdict has been seen for the claim being judged.
const NO_OUTCOME: int = -1

## Prints one smoke log line: (event: String, details: String).
var _log: Callable
## The only weapon claims are made with.
var _weapon: WeaponData
## The verdict of the claim just judged, from Combat's signals.
var _outcome: int = NO_OUTCOME


## NetLinks that hands every hit claim to `watcher` when it is judged.
class ClaimTap:
	extends NetLinks
	const CLAIM_METHOD: StringName = &"_process_claim"
	## Takes the claim (Combat's bound _process_claim) and must call it.
	var watcher: Callable

	func deliver(sender: int, action: Callable, reliable: bool) -> void:
		var watched: bool = action.get_method() == CLAIM_METHOD and watcher.is_valid()
		super.deliver(sender, watcher.bind(action) if watched else action, reliable)


## Starts logging through `log_line`; claims are for `weapon`. Configure the
## link (NetManager.links) after this, since it replaces it.
func _init(log_line: Callable, weapon: WeaponData) -> void:
	_log = log_line
	_weapon = weapon
	var tap: ClaimTap = ClaimTap.new()
	tap.local_id_source = NetManager.links.local_id_source
	tap.time_source = NetManager.links.time_source
	tap.watcher = _judge_watched
	NetManager.links = tap
	Combat.claim_rejected.connect(_on_claim_rejected)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	Combat.rounds.round_landed.connect(_on_round_landed)
	EventBus.player_left.connect(_on_player_left)


## Host: judges a client's claim (`claim`, Combat's bound _process_claim:
## sender, target id, zone, origin, direction, fire time, weapon id).
func _judge_watched(claim: Callable) -> void:
	var args: Array = claim.get_bound_arguments()
	var weapon: WeaponData = _weapon if args[6] == _weapon.id else null
	var shot: Shot = Shot.create(args[3], args[4], args[5], weapon, args[0])
	var notes: Array = _claim_notes(args[0], Combat.get_target(args[1]), args[2], shot)
	_outcome = NO_OUTCOME
	claim.call()
	_log_verdict(args[0], args[2], notes)


## Host: Combat has just judged this landing of the host's own round.
func _on_round_landed(shot: Shot, hit: HitscanResult, _velocity: Vector3, owned: bool) -> void:
	var hitbox: Hitbox = hit.collider as Hitbox
	if not owned or hitbox == null or not NetManager.is_host():
		return
	var peer_id: int = NetManager.local_peer_id()
	_log_verdict(peer_id, hitbox.zone, _claim_notes(peer_id, hitbox.damageable, hitbox.zone, shot))


func _on_claim_rejected(_peer_id: int, verdict: HitValidator.Verdict) -> void:
	_outcome = verdict


func _on_damage_dealt(_target_id: int, _amount: float, _zone: StringName, _by: int) -> void:
	_outcome = HitValidator.Verdict.ACCEPTED


## What judging `shot`, claimed by `peer_id` to strike `target` in `zone`,
## rests on: [whether the target is rewound, "rewound=… pose_age=… age=…",
## the verdict of judging it where the target stands now, unrewound].
func _claim_notes(peer_id: int, target: Damageable, zone: StringName, shot: Shot) -> Array:
	var lag: LagCompensation = Combat.lag_compensation
	var history: PositionHistory = lag.history_of(target.target_id) if target != null else null
	var rewound: bool = history != null and not history.is_empty()
	var age: float = NetManager.session_time() - shot.fire_time
	var text: String = "rewound=%s pose_age=%.3f age=%.3f" % [
		rewound, lag.pose_age_for(peer_id, shot.fire_time), age,
	]
	return [rewound, text, _present_verdict(target, zone, shot, age)]


## HitValidator.validate's verdict on `shot`, fired `age` seconds ago,
## against `target` where it stands now.
func _present_verdict(target: Damageable, zone: StringName, shot: Shot, age: float) -> String:
	if target == null or shot.weapon == null:
		return "-"
	var verdict: HitValidator.Verdict = HitValidator.Verdict.UNKNOWN_ZONE
	var origin: Vector3 = WorldOrigin.to_local(shot.origin)
	for hitbox: Hitbox in target.get_hitboxes(zone):
		verdict = HitValidator.validate(hitbox, origin, shot.direction, shot.weapon, age)
		if verdict == HitValidator.Verdict.ACCEPTED:
			break
	return HitValidator.Verdict.keys()[verdict]


func _log_verdict(peer_id: int, zone: StringName, notes: Array) -> void:
	var verdict: String = "NONE" if _outcome == NO_OUTCOME else HitValidator.Verdict.keys()[_outcome]
	var would_have: String = notes[2] if verdict == "ACCEPTED" and notes[0] else "-"
	_outcome = NO_OUTCOME
	_log.call("verdict", "peer=%d verdict=%s zone=%s %s would_have=%s" % [
		peer_id, verdict, zone, notes[1], would_have,
	])


## Host: a peer left, and Combat has forgotten it.
func _on_player_left(peer_id: int) -> void:
	if not NetManager.is_host() or peer_id == NetManager.local_peer_id():
		return
	var lag: LagCompensation = Combat.lag_compensation
	var trail: Dictionary = lag.trails.sample(peer_id, NetManager.session_time())
	_log.call("forgot", "peer=%d pose_age=%.3f trail=%s" % [
		peer_id, lag.pose_age_for(peer_id, INF),
		PositionHistory.Coverage.keys()[trail[PlayerTrails.COVERAGE]],
	])
