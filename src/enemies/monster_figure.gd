class_name MonsterFigure
extends Node3D
## A monster's body as every peer sees it. It is drawn between physics ticks
## (MonsterView) over the same MonsterPose that places its hitboxes, so what
## is aimed at is what is hit; on top of that go the cosmetic parts: the gait
## and bob, the lean into turns, breathing, the face (MonsterExpression), the
## flinch from each hit, and going down.
##
## Everything is driven by what the body is doing, never by a clock of its
## own. Its signals carry the same moments to MonsterFoley, so what is heard
## is what is seen. Nothing here affects play.

## A paw came down at `at` (canonical) on `surface` (null over nothing) with
## the body going at `speed` m/s.
signal paw_landed(at: Vector3, surface: SurfaceMaterial, speed: float)
## It began to breathe out, this far out of breath, 0 to 1.
signal breathed_out(exertion: float)
## It finished a stride.
signal strode
## It came down from a leap still going, and is braking on its paws.
signal skidded

@export var settings: MonsterFigureSettings

var gait: MonsterGait
var breath: MonsterBreath
var legs: MonsterLegs
var trunk: MonsterTrunk
var expression: MonsterExpression = MonsterExpression.new()

var _monster: Monster
var _view: MonsterView
var _skeleton: Skeleton3D
## Nothing is drawn yet, or it was hidden: the next frame starts afresh.
var _fresh: bool = true
var _slope: MonsterSlope
var _position: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
var _velocity: Vector3 = Vector3.ZERO
## What is left, by hitbox, of the pose a new state cut short, m.
var _carried: PackedVector3Array = PackedVector3Array()
## The pose this frame, kept so as not to make it anew.
var _centres: PackedVector3Array = PackedVector3Array()
var _radii: PackedFloat32Array = PackedFloat32Array()
var _cut_short: bool = false


## Builds the body every monster of `scene` is drawn with, so that the
## first to appear does not hold up a frame. For while the level loads.
static func build_ahead(scene: PackedScene) -> void:
	var monster: Monster = scene.instantiate()
	var figure: MonsterFigure = monster.get_node(^"Figure") as MonsterFigure
	MonsterFigureBuilder.mesh_for(monster.archetype.pose, figure.settings)
	monster.free()


func _ready() -> void:
	# Nowhere to be drawn yet.
	hide()
	_monster = get_parent() as Monster
	_view = MonsterView.new(_monster)
	var pose: MonsterPoseSettings = _monster.archetype.pose
	_slope = MonsterSlope.new(pose)
	gait = MonsterGait.new(settings)
	breath = MonsterBreath.new(settings)
	legs = MonsterLegs.new(settings, gait, pose)
	legs.expression = expression
	legs.paws.expression = expression
	legs.paws.landed.connect(_on_landed)
	legs.paws.alighted.connect(_on_alighted)
	# Which side it dies on, and which foreleg goes lame, goes by its id, the
	# same on every peer.
	var even: bool = _monster.get_target_id() % 2 == 0
	var falls_to: float = 1.0 if even else -1.0
	gait.lame = MonsterGait.Leg.FORE_LEFT if even else MonsterGait.Leg.FORE_RIGHT
	trunk = MonsterTrunk.new(settings, _monster.archetype, gait, breath, legs, falls_to)
	trunk.expression = expression
	trunk.centres = pose.rest_centres()
	_skeleton = MonsterBones.make_skeleton(pose)
	add_child(_skeleton)
	var body: MeshInstance3D = MonsterFigureBuilder.make_body(pose, settings)
	_skeleton.add_child(body)
	body.skeleton = NodePath("..")
	_carried.resize(MonsterPose.COUNT)
	_monster.state_entered.connect(func(_s: int, _at: float, _p: Vector3, _a: int, _l: float) -> void:
		_cut_short = true)
	# Its own references are not ready until its children are.
	(_monster.get_node(^"Damageable") as Damageable).hit_taken.connect(_on_hit_taken)


## After the monster, its parent, has moved.
func _physics_process(_delta: float) -> void:
	_view.capture(settings.teleport_distance)


func _process(delta: float) -> void:
	# It moves by itself (top_level), so while it is not being placed it must
	# not be seen either: the origin may shift under it.
	visible = _view.refresh() and not _is_out_of_sight()
	if not visible:
		_fresh = true
		return
	# As its hitboxes are tilted; down on the ground, all the way over with it.
	var pose: MonsterPoseSettings = _monster.archetype.pose
	var over: float = lerpf(pose.slope_side_share, 1.0, maxf(expression.fall, expression.lie))
	global_transform = Transform3D(
		Basis(Vector3.UP, _view.yaw) * _slope.basis_at(_view.position, _view.yaw, over),
		WorldOrigin.to_local(_view.position)
	)
	_follow_motion(delta)
	var raised: Vector4 = Vector4(
		expression.leap, expression.rake_lift, expression.rake_reach, expression.lie
	)
	expression.update(
		_monster.archetype, settings, _monster.state, _view.state_time(),
		_monster.state_aux, _monster.state_param, breath.exertion
	)
	expression.ease_down(raised, settings.limb_drop_rate, delta)
	gait.limp = lerpf(gait.limp, expression.limp, 1.0 - exp(-settings.limp_rate * delta))
	_take_pose(delta)
	trunk.place(_skeleton, delta)
	legs.paws.root = global_transform
	legs.paws.velocity = _velocity
	legs.paws.turning = trunk.turning
	legs.paws.space = get_world_3d().direct_space_state
	legs.pose(_skeleton, delta)


## Where the head is drawn, root space, m.
func head_position() -> Vector3:
	return _skeleton.get_bone_pose_position(MonsterBones.Bone.HEAD)


func _is_out_of_sight() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return false
	var reach: float = settings.visibility_range_end + settings.visibility_fade_margin
	return camera.global_position.distance_to(WorldOrigin.to_local(_view.position)) > reach


## Works out its speed and turn from where it is drawn, and moves its stride
## and breath on by them.
func _follow_motion(delta: float) -> void:
	var moved: Vector3 = _view.position - _position
	var turned: float = angle_difference(_yaw, _view.yaw)
	_position = _view.position
	_yaw = _view.yaw
	if _fresh or moved.length() > settings.teleport_distance:
		_fresh = false
		_velocity = Vector3.ZERO
		_cut_short = false
		trunk.turning = 0.0
		legs.paws.root = global_transform
		legs.paws.space = get_world_3d().direct_space_state
		legs.paws.reset()
		return
	if delta <= 0.0:
		return
	moved.y = 0.0
	var ease: float = 1.0 - exp(-settings.smoothing_rate * delta)
	var before: float = _velocity.length()
	_velocity = _velocity.lerp(moved / delta, ease)
	var speed: float = _velocity.length()
	trunk.speed = speed
	trunk.drive = lerpf(trunk.drive, (speed - before) / delta, ease * 0.5)
	trunk.turning = lerpf(trunk.turning, turned / delta, ease)
	var ground: float = 0.0
	if _monster.state != MonsterStateId.Id.DEAD:
		ground = legs.paws.pace(moved.length(), turned)
	var strides: int = gait.strides
	var stride: float = gait.advance(ground, legs.paws.pace(speed, trunk.turning), delta)
	if gait.strides > strides:
		strode.emit()
	if not expression.holds_breath:
		var effort: float = speed / maxf(_monster.archetype.run_speed, 0.01)
		effort = maxf(effort, expression.least_effort)
		if breath.advance(delta, effort, stride, gait.gallop_share()):
			breathed_out.emit(breath.exertion)


## The hitboxes' pose, eased out of whatever a new state cut short.
func _take_pose(delta: float) -> void:
	var last: PackedVector3Array = trunk.centres.duplicate() if _cut_short else trunk.centres
	MonsterPose.apply(
		_monster.archetype, _monster.state, _view.state_time(), _monster.state_aux,
		_monster.state_param, _view.head_yaw, _centres, _radii
	)
	var keep: float = exp(-settings.smoothing_rate * delta)
	for slot: int in MonsterPose.COUNT:
		if _cut_short:
			_carried[slot] = last[slot] - _centres[slot]
		_carried[slot] *= keep
		_centres[slot] += _carried[slot]
	_cut_short = false
	trunk.centres = _centres
	trunk.radii = _radii


func _on_landed(_leg: int, at: Vector3, surface: SurfaceMaterial) -> void:
	paw_landed.emit(at, surface, _velocity.length())


func _on_alighted() -> void:
	if _velocity.length() >= settings.skid_from:
		skidded.emit()


## `direction` is the way the round was going, in local (scene) space.
func _on_hit_taken(amount: float, zone: StringName, direction: Vector3) -> void:
	trunk.flinch(amount, zone, global_basis.inverse() * direction)
