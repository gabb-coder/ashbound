class_name PackSpacing
extends RefCounted
## Keeps packmates off each other: a push away from any that is closer than
## separation_distance, and a way round one that stands where a member wants
## to go. Pure: it reads the coordinator's members. Canonical metres.

## Going past a packmate slower than this, it is headed straight at them, m/s.
const DEAD_AHEAD: float = 0.01


## Which way member `id` is pushed off packmates closer than
## separation_distance, and how hard: separation_acceleration × (1 − d /
## separation_distance) away from each, across the ground, in all at most
## separation_acceleration, m/s².
static func push(
	members: Dictionary[int, PackMember], id: int, archetype: MonsterArchetype
) -> Vector3:
	var member: PackMember = members.get(id)
	if member == null or not member.position.is_finite():
		return Vector3.ZERO
	var sum: Vector3 = Vector3.ZERO
	for other_id: int in members:
		if other_id == id or not members[other_id].position.is_finite():
			continue
		var away: Vector3 = _flat(member.position - members[other_id].position)
		var distance: float = away.length()
		if distance >= archetype.separation_distance:
			continue
		var direction: Vector3 = away / distance if distance > 0.0 else _side_step(member, id, other_id)
		sum += direction * archetype.separation_acceleration * (
			1.0 - distance / archetype.separation_distance
		)
	return sum.limit_length(archetype.separation_acceleration)


## `wish` (m/s) with its way into each packmate closer than
## separation_distance turned aside, round them: none of it at that distance
## and all of it by min_spacing. A body takes time to turn aside, so the
## distance is what is left after spacing_lead_seconds of closing in on each
## other as they now do. It goes round on the side it was already
## passing on, or on its right when they are dead ahead, so two that meet
## pass each other. Between two it can get past neither way, it waits.
static func way_round(
	members: Dictionary[int, PackMember], id: int, wish: Vector3, archetype: MonsterArchetype
) -> Vector3:
	var member: PackMember = members.get(id)
	if member == null or not member.position.is_finite() or wish.is_zero_approx():
		return wish
	var way: Vector3 = wish
	var turned: bool = false
	var near: float = archetype.separation_distance
	# Two running at each other from further off than this need not turn yet.
	var heeded: float = near + 2.0 * archetype.run_speed * archetype.spacing_lead_seconds
	for other_id: int in members:
		if other_id == id or not members[other_id].position.is_finite():
			continue
		var toward: Vector3 = _flat(members[other_id].position - member.position)
		if toward.length_squared() > heeded * heeded or toward.is_zero_approx():
			continue
		var distance: float = _distance_ahead(member, members[other_id], toward, archetype)
		if distance >= near:
			continue
		toward = toward.normalized()
		var closing: float = way.dot(toward)
		if closing <= 0.0:
			continue
		var share: float = clampf(
			inverse_lerp(near, archetype.min_spacing, distance), 0.0, 1.0
		)
		var right: Vector3 = toward.cross(Vector3.UP)
		var side: float = -1.0 if way.dot(right) < -DEAD_AHEAD else 1.0
		way += (right * side - toward) * closing * share
		turned = true
	if not turned:
		return wish
	# Turned aside from one, it may be headed into another.
	for other_id: int in members:
		if other_id == id or not members[other_id].position.is_finite():
			continue
		var toward: Vector3 = _flat(members[other_id].position - member.position)
		if toward.is_zero_approx():
			continue
		if _distance_ahead(member, members[other_id], toward, archetype) < archetype.min_spacing:
			way -= toward.normalized() * maxf(way.dot(toward.normalized()), 0.0)
	return way.limit_length(wish.length())


## How far apart they will be spacing_lead_seconds from now at the rate they
## are closing, m; as far as they are when they are not.
static func _distance_ahead(
	member: PackMember, other: PackMember, toward: Vector3, archetype: MonsterArchetype
) -> float:
	var distance: float = toward.length()
	if distance <= 0.0:
		return 0.0
	var closing: float = (member.velocity() - other.velocity()).dot(toward) / distance
	return distance - maxf(closing, 0.0) * archetype.spacing_lead_seconds


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


## Two members on the very same spot part sideways, each to its own side.
static func _side_step(member: PackMember, id: int, other_id: int) -> Vector3:
	var side: float = PI * 0.5 if id > other_id else -PI * 0.5
	return MonsterMotor.forward_of(member.facing + side)
