class_name RewindCheck
extends RefCounted
## Host only: judges a claim against a moving target where the shooter saw
## it, not where it is when the claim arrives.
##
## The round is flown in the same fixed steps as HitValidator.validate. Each
## step i, at flight time t_i, is checked against the target as it stood at
## r_i = fire_time + t_i − pose_age: the moment the shooter's view showed
## when the round got there. The target's poses come from its history
## (canonical, host tick stamps) and are moved into local space once per
## sample. Pure apart from that conversion and one line-of-sight query.

## Keeps the share of a step from dividing by zero on a zero-length step, m.
const MIN_STEP_LENGTH: float = 0.000001
## Velocity slack is this share of how far a hitbox moved between W before
## and W after the rewound moment: its speed times W.
const SLACK_SHARE: float = 0.5


## What sweeping a round through the rewound poses found.
class Sweep:
	extends RefCounted
	## The claimed-zone hitbox the round met first; null if none.
	var contact: Hitbox
	## Path length from the muzzle to the contact's nearest approach, m.
	var contact_path: float = INF
	## Whether the round truly passed through the contact (within its
	## rewound radius, along the line of its step), not only within reach.
	var contact_met: bool = false
	## Flight time at the contact, s.
	var contact_time: float = INF
	## Where the round was at the contact, local space.
	var contact_point: Vector3 = Vector3.ZERO
	## The flight step the contact fell in.
	var contact_step: int = -1
	## Per target channel: path length at its earliest true crossing, m.
	var crossings: PackedFloat64Array = PackedFloat64Array()
	## Per target channel: path length where the round first went into it, m.
	var entries: PackedFloat64Array = PackedFloat64Array()
	## Path length at the earliest true crossing of another mover, m.
	var shield_path: float = INF
	## The least (distance from the muzzle − reach) of any claimed-zone
	## hitbox at any step, m: beyond the weapon's range means out of range.
	var nearest_reach: float = INF


## Judges `context`, whose history must hold at least one pose. `local_origin`
## is the round's origin in this peer's local space.
static func check(context: ClaimContext, local_origin: Vector3) -> HitValidator.Judgement:
	var settings: LagCompensationSettings = context.settings
	var shot: Shot = context.shot
	var flight: Ballistics = Ballistics.new(shot.direction, shot.weapon)
	var newest_rewind: float = shot.fire_time + flight.get_end_time() - context.pose_age
	if context.now - newest_rewind > settings.max_rewind_seconds:
		return _judged(HitValidator.Verdict.REWIND_TOO_FAR)

	var hitboxes: Array[Hitbox] = context.target.get_all_hitboxes()
	var sweep: Sweep = _sweep(context, local_origin, flight, hitboxes)
	var contact: Hitbox = sweep.contact
	if contact == null:
		if sweep.nearest_reach > shot.weapon.max_range:
			return _judged(HitValidator.Verdict.OUT_OF_RANGE)
		return _judged(HitValidator.Verdict.OFF_AIM)
	var rewound_to: float = shot.fire_time + sweep.contact_time - context.pose_age
	if context.now - rewound_to > settings.max_rewind_seconds:
		return _judged(HitValidator.Verdict.REWIND_TOO_FAR)
	# Something truly crossed clearly earlier on the path took the round first.
	var cutoff: float = sweep.contact_path - settings.zone_slack
	# A claimed zone the round only came within reach of gives way to a
	# weaker one the round went into before it passed the claimed one (or
	# within zone_slack after): beside it, or with its centre further on.
	var crossings: PackedFloat64Array = sweep.crossings
	if not sweep.contact_met:
		crossings = sweep.entries
		cutoff = sweep.contact_path + settings.zone_slack
	for hitbox: Hitbox in hitboxes:
		var crossed: bool = _crossed_before(crossings, hitbox.channel, cutoff)
		if hitbox != contact and crossed and hitbox.damage_multiplier < contact.damage_multiplier:
			return _judged(HitValidator.Verdict.WRONG_ZONE)
	if sweep.shield_path < sweep.contact_path - settings.zone_slack:
		return _judged(HitValidator.Verdict.SHIELDED)
	var space: PhysicsDirectSpaceState3D = contact.get_world_3d().direct_space_state
	if _is_path_blocked(space, local_origin, flight, sweep):
		return _judged(HitValidator.Verdict.NO_LINE_OF_SIGHT)
	if context.since_fired + HitValidator.CLOCK_TOLERANCE < sweep.contact_time:
		return _judged(HitValidator.Verdict.TOO_EARLY)
	return _judged(HitValidator.Verdict.ACCEPTED, contact)


static func _judged(verdict: HitValidator.Verdict, hitbox: Hitbox = null) -> HitValidator.Judgement:
	return HitValidator.Judgement.new(verdict, hitbox)


## Flies the round step by step against the rewound poses until a step meets
## a claimed-zone hitbox, noting every true crossing on the way. If the round
## only came within reach of it, it flies on until zone_slack past it, noting
## the true crossings and where it went into each there too.
static func _sweep(
	context: ClaimContext, local_origin: Vector3, flight: Ballistics, hitboxes: Array[Hitbox]
) -> Sweep:
	var settings: LagCompensationSettings = context.settings
	var history: PositionHistory = context.history
	var window: float = settings.rewind_window_seconds
	var sweep: Sweep = Sweep.new()
	sweep.crossings.resize(history.channels())
	sweep.crossings.fill(INF)
	sweep.entries = sweep.crossings.duplicate()
	var centres: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	var earlier: PackedVector3Array = PackedVector3Array()
	var later: PackedVector3Array = PackedVector3Array()
	var unused_radii: PackedFloat32Array = PackedFloat32Array()
	var end_time: float = flight.get_end_time()
	var flown: float = 0.0
	var step: int = 0
	var time: float = 0.0
	while time < end_time:
		var from: Vector3 = local_origin + flight.offset_at(time)
		var to: Vector3 = local_origin + flight.offset_at(time + Ballistics.STEP_SECONDS)
		var rewound: float = context.shot.fire_time + time - context.pose_age
		history.sample(rewound, centres, radii)
		history.sample(rewound - window, earlier, unused_radii)
		history.sample(rewound + window, later, unused_radii)
		var best_miss: float = INF
		for hitbox: Hitbox in hitboxes:
			var channel: int = hitbox.channel
			if channel < 0 or channel >= centres.size():
				continue
			var centre: Vector3 = WorldOrigin.to_local(centres[channel])
			var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(centre, from, to)
			var miss: float = nearest.distance_to(centre)
			var along: float = flown + from.distance_to(nearest)
			if miss <= radii[channel]:
				sweep.crossings[channel] = minf(sweep.crossings[channel], along)
				var depth: float = sqrt(radii[channel] * radii[channel] - miss * miss)
				sweep.entries[channel] = minf(sweep.entries[channel], along - depth)
			if hitbox.zone != context.zone or sweep.contact_step >= 0:
				continue
			var slack: float = SLACK_SHARE * later[channel].distance_to(earlier[channel])
			var reach: float = radii[channel] + settings.rewound_aim_tolerance + slack
			sweep.nearest_reach = minf(sweep.nearest_reach, local_origin.distance_to(centre) - reach)
			if miss <= reach and miss < best_miss:
				best_miss = miss
				sweep.contact = hitbox
				sweep.contact_path = along
				sweep.contact_point = nearest
				sweep.contact_met = _line_miss(centre, from, to) <= radii[channel]
		_note_shields(context, rewound, from, to, flown, sweep)
		if sweep.contact != null and sweep.contact_step < 0:
			var into: float = from.distance_to(sweep.contact_point) / maxf(
				from.distance_to(to), MIN_STEP_LENGTH
			)
			sweep.contact_time = time + into * Ballistics.STEP_SECONDS
			sweep.contact_step = step
		flown += from.distance_to(to)
		if sweep.contact_step >= 0 and (
			sweep.contact_met or flown >= sweep.contact_path + settings.zone_slack
		):
			return sweep
		step += 1
		time = step * Ballistics.STEP_SECONDS
	return sweep


## Notes where, along this step, the round truly crosses a hitbox of another
## mover as it stood at `rewound`.
static func _note_shields(
	context: ClaimContext, rewound: float, from: Vector3, to: Vector3, flown: float, sweep: Sweep
) -> void:
	var points: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	var count: int = mini(context.others.size(), context.settings.max_shield_candidates)
	for index: int in count:
		var other: PositionHistory = context.others[index]
		if other == null or other == context.history:
			continue
		if other.sample(rewound, points, radii) == PositionHistory.Coverage.EMPTY:
			continue
		for channel: int in points.size():
			var centre: Vector3 = WorldOrigin.to_local(points[channel])
			var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(centre, from, to)
			if nearest.distance_to(centre) <= radii[channel]:
				sweep.shield_path = minf(sweep.shield_path, flown + from.distance_to(nearest))


## How far `centre` lies from the line of the step `from` → `to`, run on
## past either end: a nearest approach just beyond the step's end is still
## where the round goes next, m.
static func _line_miss(centre: Vector3, from: Vector3, to: Vector3) -> float:
	return centre.distance_to(Geometry3D.get_closest_point_to_segment_uncapped(centre, from, to))


static func _crossed_before(paths: PackedFloat64Array, channel: int, cutoff: float) -> bool:
	return channel >= 0 and channel < paths.size() and paths[channel] < cutoff


## Whether level geometry stands anywhere on the round's path from the
## muzzle to the contact, checked one flight step at a time.
static func _is_path_blocked(
	space: PhysicsDirectSpaceState3D, local_origin: Vector3, flight: Ballistics, sweep: Sweep
) -> bool:
	for step: int in sweep.contact_step + 1:
		var time: float = step * Ballistics.STEP_SECONDS
		var from: Vector3 = local_origin + flight.offset_at(time)
		var to: Vector3 = sweep.contact_point
		if step < sweep.contact_step:
			to = local_origin + flight.offset_at(time + Ballistics.STEP_SECONDS)
		if from.is_equal_approx(to):
			continue
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, to, PhysicsLayers.WORLD
		)
		if not space.intersect_ray(query).is_empty():
			return true
	return false
