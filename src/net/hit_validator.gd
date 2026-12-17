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


## Whether a round fired `since_fired` seconds ago is one a claim can still
## be made for: not from the future, and not long since landed.
static func is_fire_time_plausible(since_fired: float) -> bool:
	return (
		is_finite(since_fired)
		and since_fired >= -CLOCK_TOLERANCE
		and since_fired <= Ballistics.MAX_FLIGHT_SECONDS + MAX_CLAIM_DELAY
	)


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
	if from.is_equal_approx(to):
		return false
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, to, PhysicsLayers.WORLD
	)
	return not space.intersect_ray(query).is_empty()
