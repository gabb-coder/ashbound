extends GutTest
## Where a monster's jaws are during a STRIKE (BiteReach), pure, on the
## Ashmaw: at the contact its head is MonsterPose's Head centre and the
## bite bite_forward ahead of it; both follow the root's place and yaw, and
## the bite follows the way the head points.

const EXACT: float = 0.0001
const LUNGE: int = MonsterFixtures.LUNGE
const RAKE: int = MonsterFixtures.RAKE
const ROOT: Vector3 = Vector3(604.0, 1.0, -598.0)

var archetype: MonsterArchetype


func before_each() -> void:
	archetype = MonsterFixtures.ashmaw()


func test_at_the_contact_the_bite_is_bite_forward_ahead_of_the_head() -> void:
	var lunge: MonsterAttack = archetype.get_attack(LUNGE)
	var t: float = lunge.contact_at
	var head: Vector3 = BiteReach.head(archetype, LUNGE, Vector3.ZERO, 0.0, 0.0, Vector3.FORWARD, t)
	# The head at rest, reached forward by the strike's 0.15 m at the contact.
	assert_almost_eq(head, Vector3(0.0, 0.95, -1.2), Vector3.ONE * EXACT, "the lunge's head")
	var bite: Vector3 = BiteReach.centre(archetype, LUNGE, Vector3.ZERO, 0.0, 0.0, Vector3.FORWARD, t)
	assert_almost_eq(bite, head + Vector3.FORWARD * lunge.bite_forward, Vector3.ONE * EXACT)
	var rake: MonsterAttack = archetype.get_attack(RAKE)
	var raking: Vector3 = BiteReach.centre(
		archetype, RAKE, Vector3.ZERO, 0.0, 0.0, Vector3.FORWARD, rake.contact_at
	)
	assert_almost_eq(raking, Vector3(0.0, 0.95, -1.2 - rake.bite_forward), Vector3.ONE * EXACT)


func test_the_head_is_where_monster_pose_has_it() -> void:
	var lunge: MonsterAttack = archetype.get_attack(LUNGE)
	for t: float in [0.0, 0.1, lunge.contact_at, lunge.travel_seconds]:
		var centres: PackedVector3Array = PackedVector3Array()
		var radii: PackedFloat32Array = PackedFloat32Array()
		MonsterPose.apply(
			archetype, MonsterStateId.Id.STRIKE, t, LUNGE, Vector3.FORWARD, 0.3, centres, radii
		)
		var head: Vector3 = BiteReach.head(archetype, LUNGE, Vector3.ZERO, 0.0, 0.3, Vector3.FORWARD, t)
		assert_almost_eq(head, centres[MonsterPose.HEAD], Vector3.ONE * EXACT, "at %.2f s" % t)


func test_both_follow_the_root_and_the_bite_follows_the_head() -> void:
	var lunge: MonsterAttack = archetype.get_attack(LUNGE)
	var t: float = lunge.contact_at
	var facing: float = PI * 0.5
	var head: Vector3 = BiteReach.head(archetype, LUNGE, ROOT, facing, 0.0, Vector3.LEFT, t)
	assert_almost_eq(head, ROOT + Vector3(-1.2, 0.95, 0.0), Vector3.ONE * EXACT, "turned to face −X")
	var turned: float = deg_to_rad(30.0)
	var looking: Vector3 = BiteReach.head(archetype, LUNGE, ROOT, facing, turned, Vector3.LEFT, t)
	var bite: Vector3 = BiteReach.centre(archetype, LUNGE, ROOT, facing, turned, Vector3.LEFT, t)
	var along: Vector3 = MonsterMotor.forward_of(facing + turned) * lunge.bite_forward
	assert_almost_eq(bite, looking + along, Vector3.ONE * EXACT, "the way the head points")
	var limit: float = deg_to_rad(archetype.max_head_yaw)
	var past: Vector3 = BiteReach.centre(archetype, LUNGE, ROOT, facing, limit * 2.0, Vector3.LEFT, t)
	var at_limit: Vector3 = BiteReach.centre(archetype, LUNGE, ROOT, facing, limit, Vector3.LEFT, t)
	assert_almost_eq(past, at_limit, Vector3.ONE * EXACT, "no further round than the head turns")
