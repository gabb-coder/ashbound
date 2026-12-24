class_name BiteReach
extends RefCounted
## Where a monster's jaws are during a STRIKE: its head (the Head hitbox
## centre MonsterPose gives, the jaw being part of the head) and the centre
## of the bite's sphere, the attack's bite_forward ahead of the head along
## the way the head points (from the head pivot). Pure: the root's
## canonical position, its yaw and the head's yaw in (radians, as Godot's),
## how the ground tilts its body (Monster.tilt), canonical points out; times
## are seconds into the STRIKE.


## The head's centre, canonical, `strike_time` s into a STRIKE of attack
## `attack_index` along `param`, with the root at `root` facing `facing` and
## the head turned `head_yaw` from straight ahead.
static func head(
	archetype: MonsterArchetype, attack_index: int, root: Vector3, facing: float,
	head_yaw: float, param: Vector3, strike_time: float, tilt: Basis = Basis.IDENTITY,
) -> Vector3:
	return root + Basis(Vector3.UP, facing) * tilt * _head_local(
		archetype, attack_index, head_yaw, param, strike_time
	)


## The bite's centre, canonical, at the same moment: bite_forward ahead of
## the head along the way it points.
static func centre(
	archetype: MonsterArchetype, attack_index: int, root: Vector3, facing: float,
	head_yaw: float, param: Vector3, strike_time: float, tilt: Basis = Basis.IDENTITY,
) -> Vector3:
	var attack: MonsterAttack = archetype.get_attack(attack_index)
	var local: Vector3 = _head_local(archetype, attack_index, head_yaw, param, strike_time)
	var points: Vector3 = local - archetype.head_pivot
	points.y = 0.0
	var ahead: Vector3 = points.normalized() if not points.is_zero_approx() else Vector3.FORWARD
	var reach: float = attack.bite_forward if attack != null else 0.0
	return root + Basis(Vector3.UP, facing) * tilt * (local + ahead * reach)


static func _head_local(
	archetype: MonsterArchetype, attack_index: int, head_yaw: float, param: Vector3,
	strike_time: float,
) -> Vector3:
	var centres: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	MonsterPose.apply(
		archetype, MonsterStateId.Id.STRIKE, strike_time, attack_index, param, head_yaw,
		centres, radii
	)
	return centres[MonsterPose.HEAD]
