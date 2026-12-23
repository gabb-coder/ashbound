class_name HitValidator
extends RefCounted
## Host-side judgement of a hit claim. A client reports the round it fired
## and what it believes that round hit; the host flies the same round
## through its own view of the world and checks that it gets there.

enum Verdict {
	ACCEPTED,
	UNKNOWN_WEAPON,
	UNKNOWN_TARGET,
	TARGET_DEAD,
	UNKNOWN_ZONE,
	UNKNOWN_SHOOTER,
	ORIGIN_MISMATCH,
	TOO_FAST,
	BAD_VECTOR,
	OUT_OF_RANGE,
	OFF_AIM,
	NO_LINE_OF_SIGHT,
	BAD_TIME,
	TOO_EARLY,
	REWIND_TOO_FAR,
	WRONG_ZONE,
	SHIELDED,
	## The shooter was down or dead when it fired (judged by Combat, which
	## knows players' conditions).
	SHOOTER_DOWN,
	## The shooter had a lid in their hands when it fired, or was at something
	## else in the story (as SHOOTER_DOWN).
	HANDS_FULL,
}

## How far outside the hitbox the claimed round may pass, in metres. Covers
## the target being in a slightly different place on the host than on the
## client.
const AIM_TOLERANCE: float = 0.5
## How far a claimed shot origin may be from where the host last saw the
## shooter, in metres. Covers eye height plus movement since the last update.
const ORIGIN_TOLERANCE: float = 4.0
## How far ahead of the host's clock a claimed fire time may be, and how much
## sooner than the round's flight a claim may arrive, in seconds. Covers the
## clocks disagreeing and the first step of travel a round is given at once.
const CLOCK_TOLERANCE: float = 0.1
## How long after its round would have arrived a claim is still heard, in
## seconds. Covers a slow link.
const MAX_CLAIM_DELAY: float = 1.0


## The outcome of judging one claim.
class Judgement:
	extends RefCounted
	var verdict: Verdict = Verdict.ACCEPTED
	## The hitbox the round met, when ACCEPTED; otherwise null. Its
	## damage_multiplier is the one that applies.
	var hitbox: Hitbox
	## When ACCEPTED against a target's history (RewindCheck): the moment
	## whose pose the round met, session s (fire time + flight − pose age).
	## NAN for a target judged where it stands now.
	var met_at: float = NAN

	func _init(with_verdict: Verdict, with_hitbox: Hitbox = null) -> void:
		verdict = with_verdict
		hitbox = with_hitbox


## Whether a round fired `since_fired` seconds ago is one a claim can still
## be made for: not from the future, and not long since landed.
static func is_fire_time_plausible(since_fired: float) -> bool:
	return (
		is_finite(since_fired)
		and since_fired >= -CLOCK_TOLERANCE
		and since_fired <= Ballistics.MAX_FLIGHT_SECONDS + MAX_CLAIM_DELAY
	)


## Judges one claim from everything in `context`. The cheap checks come
## first, in a fixed order, and the rate budget is spent before any geometry.
## A target with a history is judged where the shooter saw it (RewindCheck);
## one without is judged where it stands now.
static func judge(context: ClaimContext) -> Judgement:
	var shot: Shot = context.shot
	if shot == null or shot.weapon == null:
		return Judgement.new(Verdict.UNKNOWN_WEAPON)
	if context.target == null:
		return Judgement.new(Verdict.UNKNOWN_TARGET)
	if not context.target.is_alive():
		return Judgement.new(Verdict.TARGET_DEAD)
	var hitboxes: Array[Hitbox] = context.target.get_hitboxes(context.zone)
	if hitboxes.is_empty():
		return Judgement.new(Verdict.UNKNOWN_ZONE)
	if not context.has_shooter:
		return Judgement.new(Verdict.UNKNOWN_SHOOTER)
	if not Shot.is_plausible(shot.origin, shot.direction, shot.fire_time):
		return Judgement.new(Verdict.BAD_VECTOR)
	if shot.origin.distance_to(context.shooter_position) > ORIGIN_TOLERANCE:
		return Judgement.new(Verdict.ORIGIN_MISMATCH)
	var since_fired: float = context.since_fired
	if not is_fire_time_plausible(since_fired):
		return Judgement.new(Verdict.BAD_TIME)
	var per_shot: float = shot.weapon.seconds_per_shot()
	if context.limiter != null and not context.limiter.allow(
		context.peer_id, per_shot, shot.fire_time
	):
		return Judgement.new(Verdict.TOO_FAST)

	var local_origin: Vector3 = WorldOrigin.to_local(shot.origin)
	if context.history != null and not context.history.is_empty():
		return RewindCheck.check(context, local_origin)
	# A zone can have several hitboxes (two arms); any one of them will do.
	var verdict: Verdict = Verdict.UNKNOWN_ZONE
	for hitbox: Hitbox in hitboxes:
		verdict = validate(hitbox, local_origin, shot.direction, shot.weapon, since_fired)
		if verdict == Verdict.ACCEPTED:
			return Judgement.new(verdict, hitbox)
	return Judgement.new(verdict)


## Flies the claimed round through the host's own world. `origin` is in the
## host's local space, `direction` must be a unit vector and `since_fired` is
## how long ago the claim says the round left, in seconds.
static func validate(
	hitbox: Hitbox,
	origin: Vector3,
	direction: Vector3,
	weapon: WeaponData,
	since_fired: float = INF,
) -> Verdict:
	if not Shot.is_plausible(origin, direction, 0.0):
		return Verdict.BAD_VECTOR

	var flight: Ballistics = Ballistics.new(direction, weapon)
	var target: Vector3 = hitbox.global_position
	var reach: float = hitbox.radius + AIM_TOLERANCE
	var space: PhysicsDirectSpaceState3D = hitbox.get_world_3d().direct_space_state
	var end_time: float = flight.get_end_time()
	var time: float = 0.0
	while time < end_time:
		var from: Vector3 = origin + flight.offset_at(time)
		var to: Vector3 = origin + flight.offset_at(time + Ballistics.STEP_SECONDS)
		var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(target, from, to)
		var arrives: bool = nearest.distance_to(target) <= reach
		if _is_blocked(space, from, nearest if arrives else to):
			return Verdict.NO_LINE_OF_SIGHT
		if arrives:
			var into: float = from.distance_to(nearest) / maxf(from.distance_to(to), 0.000001)
			var arrival: float = time + into * Ballistics.STEP_SECONDS
			return Verdict.TOO_EARLY if since_fired + CLOCK_TOLERANCE < arrival else Verdict.ACCEPTED
		time += Ballistics.STEP_SECONDS

	var out_of_reach: bool = origin.distance_to(target) > weapon.max_range + reach
	return Verdict.OUT_OF_RANGE if out_of_reach else Verdict.OFF_AIM


static func _is_blocked(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	return not from.is_equal_approx(to) and WorldRay.is_blocked(space, from, to)
