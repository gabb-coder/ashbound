class_name MonsterLegs
extends RefCounted
## Bends each of a monster's legs to reach its paw (TwoBoneIk). Where the
## paws are is MonsterPaws' business; on top of that this stretches them out
## in a leap, raises the one that rakes, lays them under a body that has lain
## down, and folds them on one that has fallen. Legs are bent in the root's own space, where the bones are.

## The paws it digs with, by MonsterExpression.dig_paw.
const DIGGERS: Array[int] = [MonsterGait.Leg.FORE_LEFT, MonsterGait.Leg.FORE_RIGHT]

## Where the paws are; what the body is doing is given to it.
var paws: MonsterPaws
var expression: MonsterExpression
## The chest and haunches as the bones have them, in the root's space.
var chest: Transform3D = Transform3D.IDENTITY
var haunch: Transform3D = Transform3D.IDENTITY
## Puts a paw of the standing body where it lies once the body is down.
var fallen: Transform3D = Transform3D.IDENTITY

var _settings: MonsterFigureSettings
var _joints: Array[Vector3] = []


func _init(settings: MonsterFigureSettings, gait: MonsterGait, pose: MonsterPoseSettings) -> void:
	_settings = settings
	var homes: Array[Vector3] = []
	for leg: int in MonsterGait.LEGS:
		var fore: bool = MonsterBones.is_fore(leg)
		var joint: Vector3 = MonsterBones.on_side(
			MonsterBones.SHOULDER if fore else MonsterBones.HIP, leg
		)
		_joints.append(joint)
		var under: Vector3 = (pose.chest_centre if fore else pose.haunch_centre) + joint
		homes.append(Vector3(under.x, 0.0, under.z))
	paws = MonsterPaws.new(settings, gait, homes)


## Moves the paws on by `delta` s and bends the legs on `skeleton` to them.
func pose(skeleton: Skeleton3D, delta: float) -> void:
	for leg: int in MonsterGait.LEGS:
		var swing: float = paws.move(leg, delta) if expression.fall <= 0.0 else 0.0
		_bend(skeleton, leg, swing)


## Bends `leg` to its paw. `swing` (0 to 1) folds the paw back.
func _bend(skeleton: Skeleton3D, leg: int, swing: float) -> void:
	var fore: bool = MonsterBones.is_fore(leg)
	var body: Transform3D = chest if fore else haunch
	var full_fold: float = deg_to_rad(_settings.paw_fold)
	var fold: float = full_fold * swing
	var paw: Vector3 = paws.root.affine_inverse() * WorldOrigin.to_local(paws.position_of(leg))
	if expression.leap > 0.0:
		paw = paw.lerp(_leaping(leg), expression.leap)
		fold = lerpf(fold, full_fold * (0.3 if fore else 1.2), expression.leap)
	if leg == MonsterGait.Leg.FORE_LEFT and expression.rake_lift > 0.0:
		var reach: float = expression.rake_reach
		var raised: Vector3 = paws.home_of(leg) + Vector3(
			0.0, _settings.rake_lift, -_settings.rake_draw - _settings.rake_reach * reach
		)
		paw = paw.lerp(raised, expression.rake_lift)
		fold = lerpf(fold, full_fold * (1.0 - 1.6 * reach), expression.rake_lift)
	if expression.dig_ahead > 0.0 and leg == DIGGERS[expression.dig_paw]:
		paw += Vector3(0.0, expression.dig_up, -expression.dig_ahead)
		fold = lerpf(fold, full_fold, expression.dig_up)
	if expression.lie > 0.0:
		var ahead_by: float = _settings.lying_fore_reach if fore else _settings.lying_hind_reach
		paw = paw.lerp(paws.home_of(leg) + Vector3.FORWARD * ahead_by, expression.lie)
	if expression.fall > 0.0:
		paw = paw.lerp(_lying(leg), expression.fall)
	var turn: Basis = Basis(Vector3.RIGHT, -fold)
	var up: Vector3 = turn * (MonsterBones.FORE_ANKLE if fore else MonsterBones.HIND_ANKLE)
	var joint: Vector3 = body * _joints[leg]
	var upper: float = MonsterBones.FORE_UPPER if fore else MonsterBones.HIND_UPPER
	var lower: float = MonsterBones.FORE_LOWER if fore else MonsterBones.HIND_LOWER
	# Elbows bend back; stifles bend forward.
	var pole: Vector3 = body.basis * (Vector3.BACK if fore else Vector3.FORWARD)
	var ankle: Vector3 = TwoBoneIk.reach(joint, paw + up, upper, lower)
	var knee: Vector3 = TwoBoneIk.solve(joint, ankle, upper, lower, pole)
	paw = ankle - up
	var ahead: Vector3 = body.basis * Vector3.FORWARD
	var bones: Array[Transform3D] = [
		TwoBoneIk.segment(joint, knee, ahead), TwoBoneIk.segment(knee, ankle, ahead),
		TwoBoneIk.segment(ankle, paw, ahead), Transform3D(turn, paw),
	]
	for part: int in MonsterBones.PARTS:
		skeleton.set_bone_pose(MonsterBones.leg_bone(leg, part), bones[part])


## A paw stretched out in a leap, root space: forepaws ahead, hind behind.
func _leaping(leg: int) -> Vector3:
	var way: float = -1.0 if MonsterBones.is_fore(leg) else 1.0
	return paws.home_of(leg) + Vector3(0.0, _settings.leap_height, way * _settings.leap_reach)


## A paw of a body lying on its side, root space: folded, and resting on the
## ground or on the leg under it.
func _lying(leg: int) -> Vector3:
	var gather: float = 0.12 if MonsterBones.is_fore(leg) else -0.14
	var at: Vector3 = fallen * (paws.home_of(leg) + Vector3(0.0, 0.16, gather))
	at.y = clampf(at.y, 0.03, 0.14)
	return at
