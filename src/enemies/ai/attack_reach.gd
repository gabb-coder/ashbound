class_name AttackReach
extends RefCounted
## Which of a monster's attacks reaches a quarry, and whether the quarry is
## in front of it. Pure: distances are metres across the ground, from the
## monster's root to the quarry's feet, yaws radians as Godot's (0 faces
## −Z, positive turns left), angles degrees.


## The index of the attack of `archetype`'s to use on a quarry `distance` m
## away (root to feet, so less the victim's capsule radius, as the ranges
## are measured to the capsule): the closest-reaching attack whose range
## holds them (the rake, close in); else, for a quarry between the end of
## one attack's range and the start of a longer one's, the closest-reaching
## attack that still reaches them (the lunge, whose strike stops at its
## victim); -1 when none reaches so far.
static func pick(archetype: MonsterArchetype, distance: float) -> int:
	var to_capsule: float = distance - archetype.victim_capsule_radius
	var held: int = -1
	var reaching: int = -1
	for index: int in archetype.attacks.size():
		var attack: MonsterAttack = archetype.attacks[index]
		if to_capsule > attack.max_range:
			continue
		if reaching < 0 or attack.max_range < archetype.attacks[reaching].max_range:
			reaching = index
		var holds: bool = to_capsule >= attack.min_range
		if holds and (held < 0 or attack.max_range < archetype.attacks[held].max_range):
			held = index
	return held if held >= 0 else reaching


## How much less far it bites with its body tilted by `tilt`, m: going up a
## hill its head comes up and back. None on level ground, across a hill or
## down it. It is that much nearer its quarry before it attacks.
static func lost_to_hill(archetype: MonsterArchetype, tilt: Basis) -> float:
	var head: Vector3 = archetype.pose.head_centre
	return maxf((tilt * head).z - head.z, 0.0)


## Whether a quarry `offset` away (from the root, only x and z read) is
## within `angle` degrees either way of where a body facing `facing` looks.
static func in_front(facing: float, offset: Vector3, angle: float) -> bool:
	var flat: Vector3 = Vector3(offset.x, 0.0, offset.z)
	if flat.is_zero_approx():
		return true
	var off: float = absf(angle_difference(facing, MonsterMotor.yaw_of(flat)))
	return off <= deg_to_rad(angle)


## The furthest off a quarry's feet may be for some attack to reach them, m.
static func furthest(archetype: MonsterArchetype) -> float:
	var reach: float = 0.0
	for attack: MonsterAttack in archetype.attacks:
		reach = maxf(reach, attack.max_range)
	return reach + archetype.victim_capsule_radius


## How far from a quarry's feet it heads for to attack, m: arrive_distance
## short of the middle of the longest-reaching attack's range (out to the
## capsule). Its way there counts as done anywhere within arrive_distance of
## that goal, so coming in it stops in the middle of the range, and wherever
## it stops an attack reaches.
static func close_in_distance(archetype: MonsterArchetype) -> float:
	var reach: float = 0.0
	var best: float = -INF
	for attack: MonsterAttack in archetype.attacks:
		if attack.max_range > best:
			best = attack.max_range
			reach = (attack.min_range + attack.max_range) * 0.5
	return maxf(reach - archetype.arrive_distance, 0.0) + archetype.victim_capsule_radius
