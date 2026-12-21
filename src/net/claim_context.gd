class_name ClaimContext
extends RefCounted
## Everything the host needs to judge one hit claim (HitValidator.judge),
## gathered up front so the judgement itself reads no globals.
##
## Clocks: "session" is the session clock, NetManager.session_time(), in
## seconds. Positions: "canonical" is WorldOrigin.to_world space, the same
## on every peer; nothing here is in a peer's local space.

## The peer the claim came from: its rate budget is the one spent.
var peer_id: int = 0
## The target claimed to be hit; null when the claimed target_id is unknown.
var target: Damageable
## The hit zone the claim names, such as &"head".
var zone: StringName = &""
## The round: origin canonical, direction a unit vector, fire_time on the
## shooter's session clock, weapon the host's own copy of the data (null for
## an unknown weapon id).
var shot: Shot
## When the host judges the claim, session clock, s.
var now: float = 0.0
## A: how old, on the shooter's view, the target poses were that its rounds
## met, s. 0 for the host's own shots; for a client, its view delay plus one
## physics tick, as it last reported it.
var pose_age: float = 0.0
## The target's recent per-hitbox poses: canonical points, stamped with host
## tick stamps (session clock). Null or empty for a target with no history
## (static targets), which are judged where they stand now.
var history: PositionHistory
## Histories of other movers near the round's path, as `history` is for the
## target. Each holds its own hitbox radii. Checked for shielding the target.
var others: Array[PositionHistory] = []
## Rewind tuning.
var settings: LagCompensationSettings
## The host's per-peer rate budget. Combat always sets its own; null skips
## the rate check, for tests that do not exercise it.
var limiter: ClaimRateLimiter
## Where the host believes the shooter's feet were when the round was fired,
## canonical: their trail at fire_time when it covers it, else their latest
## reported position.
var shooter_position: Vector3 = Vector3.ZERO
## Whether the host knows where the shooter is at all.
var has_shooter: bool = false

## How long before `now` the round was fired, s: `now − shot.fire_time`.
## NAN without a shot. Read-only: it always follows `now` and the shot.
var since_fired: float:
	get:
		return now - shot.fire_time if shot != null else NAN
	set(_value):
		push_error("ClaimContext.since_fired follows now and shot.fire_time; set those")
