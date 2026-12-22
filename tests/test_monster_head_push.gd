extends GutTest
## The light stagger's knock on a monster looking aside: the head and throat
## are pushed along the hit as the root has it (MonsterPose's param is root
## space), not along the way the head is turned. No scene, no physics.

const TOLERANCE: float = 0.0001
const STAGGER: int = MonsterStateId.Id.STAGGER
## The hit came from the monster's right, root space; any length.
const HIT: Vector3 = Vector3(2.0, 0.0, 0.0)
## Looking well aside, inside max_head_yaw, radians.
const LOOKING_ASIDE: float = 0.8

var _archetype: MonsterArchetype


func before_each() -> void:
	_archetype = MonsterFixtures.ashmaw()


## The head and throat centres `t` s into a light stagger along `hit`, the
## head turned `yaw` radians.
func _knocked(t: float, hit: Vector3, yaw: float) -> PackedVector3Array:
	var centres: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	MonsterPose.apply(
		_archetype, STAGGER, t, MonsterStateId.STAGGER_LIGHT, hit, yaw, centres, radii
	)
	return PackedVector3Array([centres[MonsterPose.THROAT], centres[MonsterPose.HEAD]])


func test_a_turned_head_is_knocked_along_the_hit_in_root_space() -> void:
	var peak: float = _archetype.pose.light_push_seconds
	var knocked: PackedVector3Array = _knocked(peak, HIT, LOOKING_ASIDE)
	var unknocked: PackedVector3Array = _knocked(peak, Vector3.ZERO, LOOKING_ASIDE)
	var push: Vector3 = HIT.normalized() * _archetype.pose.light_head_push
	for index: int in knocked.size():
		var moved: Vector3 = knocked[index] - unknocked[index]
		assert_almost_eq(moved, push, Vector3.ONE * TOLERANCE, "along the hit, not the gaze")
	var straight: PackedVector3Array = _knocked(peak, HIT, 0.0)
	var straight_moved: Vector3 = straight[1] - _knocked(peak, Vector3.ZERO, 0.0)[1]
	assert_almost_eq(straight_moved, push, Vector3.ONE * TOLERANCE, "the same looking ahead")
