class_name MonsterBones
extends RefCounted
## The bones a monster's figure is drawn on, and where they rest. The limbs
## are the Ashmaw's, as MonsterFigureBuilder's shape is; a monster built
## differently needs its own. None is
## another's child: MonsterFigure and MonsterLegs place each one, every
## frame, in the root's own space (on the ground, forward = -Z, metres).

enum Bone {
	HAUNCH, BELLY, CHEST, NECK, HEAD, JAW, EAR_LEFT, EAR_RIGHT, THROAT, TAIL, TAIL_TIP,
	# Four to a leg, in MonsterGait's order of legs: the upper part, the
	# lower, the foot below the wrist or hock, and the paw.
	LEG_FIRST,
}
## Parts of a leg, added to its first bone.
enum Part { UPPER, LOWER, FOOT, PAW }
const PARTS: int = 4
const COUNT: int = Bone.LEG_FIRST + MonsterGait.LEGS * PARTS

## Lengths of the front leg's upper and lower parts and of its foot, m.
const FORE_UPPER: float = 0.37
const FORE_LOWER: float = 0.37
const FORE_FOOT: float = 0.1
## And of the hind leg's, whose foot is the long part below the hock.
const HIND_UPPER: float = 0.34
const HIND_LOWER: float = 0.35
const HIND_FOOT: float = 0.24
## From the paw up to the wrist, and up to the hock, as the paw stands.
const FORE_ANKLE: Vector3 = Vector3(0.0, 0.1, 0.02)
const HIND_ANKLE: Vector3 = Vector3(0.0, 0.22, 0.1)
## Where the legs join the body: the shoulders from the chest's centre and
## the hips from the haunches', on the left (x is mirrored on the right).
const SHOULDER: Vector3 = Vector3(-0.17, 0.05, -0.02)
const HIP: Vector3 = Vector3(-0.14, 0.08, 0.04)
## The jaw's hinge and the ears' roots, from the head's centre.
const JAW_HINGE: Vector3 = Vector3(0.0, -0.06, 0.05)
const EAR_ROOT: Vector3 = Vector3(-0.1, 0.09, 0.1)
## The tail's root from the haunches' centre, and the length of its first part.
const TAIL_ROOT: Vector3 = Vector3(0.0, 0.1, 0.36)
const TAIL_LENGTH: float = 0.24


## The bone for `part` (a Part) of `leg` (a MonsterGait.Leg).
static func leg_bone(leg: int, part: int) -> int:
	return Bone.LEG_FIRST + leg * PARTS + part


static func is_fore(leg: int) -> bool:
	return leg == MonsterGait.Leg.FORE_LEFT or leg == MonsterGait.Leg.FORE_RIGHT


static func is_left(leg: int) -> bool:
	return leg == MonsterGait.Leg.HIND_LEFT or leg == MonsterGait.Leg.FORE_LEFT


## `offset`, given for the left side, for `leg`'s side.
static func on_side(offset: Vector3, leg: int) -> Vector3:
	return offset if is_left(leg) else Vector3(-offset.x, offset.y, offset.z)


## Where each bone rests, for a body whose hitboxes rest as `pose` has them.
## The spine's bones rest where they are drawn. A leg's rest in a line down
## from the origin, straight, so that skin can stretch over its joints. The
## others carry their parts alone and rest at the origin.
static func rests(pose: MonsterPoseSettings) -> Array[Transform3D]:
	var found: Array[Transform3D] = []
	found.resize(COUNT)
	found.fill(Transform3D.IDENTITY)
	found[Bone.HAUNCH].origin = pose.haunch_centre
	found[Bone.BELLY].origin = pose.belly_centre
	found[Bone.CHEST].origin = pose.chest_centre
	found[Bone.HEAD].origin = pose.head_centre
	found[Bone.NECK].origin = neck_between(pose.chest_centre, pose.head_centre)
	found[Bone.TAIL].origin = pose.haunch_centre + TAIL_ROOT
	found[Bone.TAIL_TIP].origin = found[Bone.TAIL].origin + Vector3(0.0, 0.0, TAIL_LENGTH)
	for leg: int in MonsterGait.LEGS:
		var down: float = 0.0
		var lengths: Vector3 = leg_lengths(leg)
		for part: int in PARTS:
			found[leg_bone(leg, part)].origin = Vector3.DOWN * down
			if part < Part.PAW:
				down += lengths[part]
	return found


## How long `leg`'s upper and lower parts and its foot are, m.
static func leg_lengths(leg: int) -> Vector3:
	if is_fore(leg):
		return Vector3(FORE_UPPER, FORE_LOWER, FORE_FOOT)
	return Vector3(HIND_UPPER, HIND_LOWER, HIND_FOOT)


## The middle of the neck, between a chest and a head centred there.
static func neck_between(chest: Vector3, head: Vector3) -> Vector3:
	return chest.lerp(head, 0.6)


## A skeleton with every bone at rest.
static func make_skeleton(pose: MonsterPoseSettings) -> Skeleton3D:
	var skeleton: Skeleton3D = Skeleton3D.new()
	skeleton.name = "Skeleton"
	var at_rest: Array[Transform3D] = rests(pose)
	for bone: int in COUNT:
		skeleton.add_bone("bone_%02d" % bone)
		skeleton.set_bone_rest(bone, at_rest[bone])
		skeleton.set_bone_pose(bone, at_rest[bone])
	return skeleton
