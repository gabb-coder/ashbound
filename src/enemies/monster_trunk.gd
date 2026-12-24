class_name MonsterTrunk
extends RefCounted
## Places every bone of a monster but its legs': the spine over the
## hitboxes' pose, with the bob, lean, flex and flinch on top; the head,
## which it carries steadier than its back, with the jaw, ears and throat
## sac; and the tail trailing behind its turns.

const Bone = MonsterBones.Bone

## What the body is doing this frame, given to place(). Its hitboxes'
## centres and radii (MonsterPose's slots, root space, m):
var centres: PackedVector3Array = PackedVector3Array()
var radii: PackedFloat32Array = PackedFloat32Array()
## Its speed (m/s), how hard it is speeding up (m/s², negative braking) and
## how fast it is turning (rad/s, positive to the left).
var speed: float = 0.0
var drive: float = 0.0
var turning: float = 0.0
var expression: MonsterExpression

var _settings: MonsterFigureSettings
var _archetype: MonsterArchetype
var _gait: MonsterGait
var _breath: MonsterBreath
var _legs: MonsterLegs
var _reaction: HitReaction
## Which way it goes down: 1 or -1.
var _side: float
var _head_pitch: float = 0.0
var _jaw: float = 0.0
var _ears: float = 0.0
var _aside: float = 0.0
var _tail_swing: float = 0.0


func _init(
	settings: MonsterFigureSettings, archetype: MonsterArchetype, gait: MonsterGait,
	breath: MonsterBreath, legs: MonsterLegs, falls_to: float
) -> void:
	_settings = settings
	_archetype = archetype
	_gait = gait
	_breath = breath
	_legs = legs
	_side = falls_to
	_reaction = HitReaction.new(settings.reaction)


## A hit for `amount` on `zone`, going `direction` in the root's own space.
func flinch(amount: float, zone: StringName, direction: Vector3) -> void:
	_reaction.hit(amount, zone, direction)


## Places the bones on `skeleton`, `delta` s after the last time, and tells
## the legs where they join it.
func place(skeleton: Skeleton3D, delta: float) -> void:
	_express(delta)
	var pose: MonsterPoseSettings = _archetype.pose
	var tilt: Vector2 = _reaction.step(delta)
	var middle: Vector3 = centres[MonsterPose.BELLY]
	var rocked: Transform3D = _about(middle, Basis.from_euler(
		Vector3(deg_to_rad(tilt.x), 0.0, deg_to_rad(tilt.y))
	))
	var fall: Transform3D = _fallen(expression.fall)
	_legs.fallen = _fallen(1.0)
	var whole: Transform3D = fall * rocked

	# The trunk pitches as it drives and brakes, leans into turns and bends
	# with the gallop; the head is carried steadier than all of that.
	var rise: float = _gait.bob() * clampf(speed / _settings.trot_from, 0.0, 1.0)
	rise += expression.leap * _settings.leap_height * 0.5
	# A lame one throws its head up off the bad leg, and rolls away from it.
	var walking: float = clampf(speed / maxf(_archetype.yield_speed, 0.01), 0.0, 1.0)
	var favour: float = _gait.favour() * walking
	var nod: float = favour * _settings.limp_nod
	var off_lame: float = -1.0 if MonsterBones.is_left(_gait.lame) else 1.0
	var pitch: float = deg_to_rad(clampf(
		drive * _settings.pitch_per_acceleration, -_settings.max_pitch, _settings.max_pitch
	))
	var lean: float = clampf(
		turning * _settings.lean_per_yaw_rate,
		-deg_to_rad(_settings.max_lean), deg_to_rad(_settings.max_lean)
	)
	lean += off_lame * deg_to_rad(_settings.limp_roll) * maxf(favour, 0.0)
	var lifted: Transform3D = whole * Transform3D(Basis.IDENTITY, Vector3.UP * rise)
	var trunk: Transform3D = lifted * _about(middle, Basis(Vector3.RIGHT, pitch))
	var chest_at: Vector3 = centres[MonsterPose.CHEST] + Vector3.UP * nod * 0.5
	var haunch_at: Vector3 = centres[MonsterPose.HAUNCH]
	var spine: float = _slope(haunch_at, chest_at) - _slope(pose.haunch_centre, pose.chest_centre)
	var flex: float = deg_to_rad(_settings.spine_flex) * _gait.flex() * 0.5
	var chest: Transform3D = trunk * _bone(chest_at, spine + flex, lean)
	var haunch: Transform3D = trunk * _bone(haunch_at, spine - flex, lean)
	_legs.chest = chest
	_legs.haunch = haunch
	var heaved: Basis = Basis.from_scale(Vector3.ONE * (1.0 + _breath.heave()))
	skeleton.set_bone_pose(Bone.CHEST, chest * Transform3D(heaved, Vector3.ZERO))
	skeleton.set_bone_pose(Bone.HAUNCH, haunch)
	skeleton.set_bone_pose(Bone.BELLY, trunk * _bone(middle, spine, lean))
	var steadied: Vector3 = Vector3.UP * (rise * _settings.head_bob_share + nod)
	_place_head(skeleton, whole * Transform3D(Basis.IDENTITY, steadied), chest)
	_place_tail(skeleton, haunch, delta)


## The face takes up what the state asks of it.
func _express(delta: float) -> void:
	var blend: float = 1.0 - exp(-_settings.expression_rate * delta)
	_head_pitch = lerpf(_head_pitch, expression.head_pitch, blend)
	_ears = lerpf(_ears, expression.ears, blend)
	_aside = lerpf(_aside, expression.aside, blend)
	_jaw = expression.jaw if expression.jaw_is_exact else lerpf(_jaw, expression.jaw, blend)


## Skull, jaw, ears, throat sac and the neck behind them.
func _place_head(skeleton: Skeleton3D, frame: Transform3D, chest: Transform3D) -> void:
	var pose: MonsterPoseSettings = _archetype.pose
	var pivot: Vector3 = _archetype.head_pivot
	var out: Vector3 = centres[MonsterPose.HEAD] - pivot
	var turned: Basis = Basis(Vector3.UP, atan2(-out.x, -out.z))
	var listening: Basis = (
		Basis(Vector3.UP, _side * deg_to_rad(_settings.head_aside) * _aside)
		* Basis(Vector3.BACK, _side * deg_to_rad(_settings.head_cock) * _aside)
	)
	var head: Transform3D = frame * Transform3D(
		turned * listening * Basis(Vector3.RIGHT, deg_to_rad(_head_pitch)),
		centres[MonsterPose.HEAD]
	)
	var lying: float = minf(head.origin.y, _settings.fallen_head_height)
	head.origin.y = lerpf(head.origin.y, lying, expression.fall)
	skeleton.set_bone_pose(Bone.HEAD, head)
	skeleton.set_bone_pose(Bone.JAW, head * Transform3D(
		Basis(Vector3.RIGHT, -deg_to_rad(_jaw)), MonsterBones.JAW_HINGE
	))
	for side: float in [-1.0, 1.0]:
		var root: Vector3 = MonsterBones.EAR_ROOT * Vector3(-side, 1.0, 1.0)
		var set_back: Basis = Basis(Vector3.RIGHT, deg_to_rad(90.0 - _ears))
		var splay: Basis = Basis(Vector3.BACK, -side * deg_to_rad(_settings.ear_splay))
		var ear: int = Bone.EAR_LEFT if side < 0.0 else Bone.EAR_RIGHT
		skeleton.set_bone_pose(ear, head * Transform3D(splay * set_back, root))
	var sac: Transform3D = frame * Transform3D(
		turned * Basis.from_scale(Vector3.ONE * radii[MonsterPose.THROAT]),
		centres[MonsterPose.THROAT]
	)
	sac.origin.y = maxf(sac.origin.y, radii[MonsterPose.THROAT] * 0.6)
	skeleton.set_bone_pose(Bone.THROAT, sac)
	var rest: Vector3 = (pose.head_centre - pose.chest_centre).normalized()
	var reach: Vector3 = chest.basis.inverse() * (head.origin - chest.origin)
	var bend: Basis = Basis(Quaternion(rest, reach.normalized()))
	skeleton.set_bone_pose(Bone.NECK, Transform3D(
		chest.basis * bend, MonsterBones.neck_between(chest.origin, head.origin)
	))


## The tail droops, and swings out as the haunches turn away from under it.
func _place_tail(skeleton: Skeleton3D, haunch: Transform3D, delta: float) -> void:
	var limit: float = deg_to_rad(_settings.max_tail_swing)
	var wanted: float = clampf(-turning * _settings.tail_lag_seconds, -limit, limit)
	_tail_swing = lerpf(_tail_swing, wanted, 1.0 - exp(-_settings.smoothing_rate * 0.4 * delta))
	var turn: Basis = Basis(Vector3.UP, _tail_swing)
	var root: Transform3D = haunch * Transform3D(
		turn * Basis(Vector3.RIGHT, deg_to_rad(_settings.tail_droop)), MonsterBones.TAIL_ROOT
	)
	skeleton.set_bone_pose(Bone.TAIL, root)
	skeleton.set_bone_pose(Bone.TAIL_TIP, root * Transform3D(
		turn * Basis(Vector3.RIGHT, deg_to_rad(_settings.tail_tip_droop)),
		Vector3(0.0, 0.0, MonsterBones.TAIL_LENGTH)
	))


## The whole body gone `share` of the way over onto its side; which side
## is the same on every peer.
func _fallen(share: float) -> Transform3D:
	if share <= 0.0:
		return Transform3D.IDENTITY
	var standing: Vector3 = _archetype.pose.belly_centre
	var lying: Vector3 = Vector3(0.0, lerpf(standing.y, _settings.fallen_height, share), standing.z)
	var roll: Basis = Basis(Vector3.BACK, _side * deg_to_rad(_settings.fallen_roll) * share)
	return Transform3D(roll, lying) * Transform3D(Basis.IDENTITY, -standing)


static func _about(point: Vector3, turn: Basis) -> Transform3D:
	return Transform3D(turn, point - turn * point)


static func _bone(at: Vector3, pitch: float, lean: float) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, lean), at)


## How steeply the line from `behind` to `ahead` climbs, radians.
static func _slope(behind: Vector3, ahead: Vector3) -> float:
	return atan2(ahead.y - behind.y, behind.z - ahead.z)
