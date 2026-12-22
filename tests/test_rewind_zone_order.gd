extends GutTest
## RewindCheck against the Ashmaw's real poses: a round that truly goes into
## its head or chest before (or instead of) its throat is refused as a
## throat hit, wherever it grazed the throat and wherever a flight step
## ended; a round into the throat first stands. The shots are ones a
## modified client could send: the host must not take them as weak-point
## hits.

const SETTINGS: LagCompensationSettings = preload("res://src/net/default_lag_compensation.tres")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
const SHOOTER: int = 7
const TICKS_PER_SECOND: int = 60
const TICK: float = 1.0 / TICKS_PER_SECOND
## Host session time when claims are judged, s.
const NOW: float = 100.0
## How long before NOW the round was fired, and the shooter's pose age, s.
const FIRE_AGE: float = 0.3
const POSE_AGE: float = 0.1
const ZONES: Array[StringName] = [&"throat", &"head", &"body", &"body", &"body"]
const MULTIPLIERS: Array[float] = [2.5, 1.0, 1.0, 1.0, 1.0]
const THROAT: int = 0
const HEAD: int = 1
const CHEST: int = 2
## Where a still monster stands, canonical.
const ROOT: Vector3 = Vector3(0.0, 0.0, -40.0)
const HOWL_SECONDS: float = 0.6
## How far back along the line of fire the shooter stands, m.
const STAND_OFF: float = 8.0
## How far a round through the throat's centre turns from the line through
## the head's (or howling chest's) centre and the throat's: off the axis,
## yet into that zone first, degrees.
const OFF_HEAD_AXIS: float = 30.0
const OFF_CHEST_AXIS: float = 50.0
## A running monster: its speed (the Ashmaw's run, m/s), where its run
## starts at NOW, and how far square to the run the shooter stands, m.
const RUN_SPEED: float = 6.5
const RUN_ROOT: Vector3 = Vector3(0.0, 0.0, -12.0)
const SIDE_ON: float = 12.0
## How far behind the throat, along the run, a round passes: inside the
## throat, but through the chest first unless the pose moved, m.
const BEHIND_THROAT: float = 0.15

var _arch: MonsterArchetype
var _target: Damageable
var _hitboxes: Array[Hitbox] = []


func before_each() -> void:
	WorldOrigin.reset()
	_arch = MonsterFixtures.ashmaw()
	var root: Node3D = Node3D.new()
	_target = Damageable.new()
	root.add_child(_target)
	_hitboxes.clear()
	for index: int in ZONES.size():
		var hitbox: Hitbox = Hitbox.new()
		hitbox.damageable = _target
		hitbox.zone = ZONES[index]
		hitbox.damage_multiplier = MULTIPLIERS[index]
		root.add_child(hitbox)
		_hitboxes.append(hitbox)
	add_child_autofree(root)


func after_each() -> void:
	WorldOrigin.reset()


func test_a_throat_claim_through_the_head_first_is_refused() -> void:
	var pose: Array = _pose(ROOT, 0.0, MonsterStateId.Id.ROAM, 0.0)
	var history: PositionHistory = _still(pose)
	var throat: Vector3 = _centre(pose, THROAT)
	var eye: Vector3 = _past(_centre(pose, HEAD), throat, OFF_HEAD_AXIS)
	_assert_verdict(history, eye, throat, HitValidator.Verdict.WRONG_ZONE, "head, then throat")
	var front: Vector3 = throat + Vector3.FORWARD * STAND_OFF
	var judgement: HitValidator.Judgement = _assert_verdict(
		history, front, throat, HitValidator.Verdict.ACCEPTED, "into the throat first"
	)
	assert_eq(judgement.hitbox, _hitboxes[THROAT])


func test_while_it_howls_a_throat_claim_through_the_chest_is_refused() -> void:
	var pose: Array = _pose(ROOT, 0.0, MonsterStateId.Id.HOWL, HOWL_SECONDS)
	var throat: Vector3 = _centre(pose, THROAT)
	var eye: Vector3 = _past(_centre(pose, CHEST), throat, OFF_CHEST_AXIS)
	_assert_verdict(_still(pose), eye, throat, HitValidator.Verdict.WRONG_ZONE)


## The round passes 0.36 m from the throat's centre (0.16 m radius) and goes
## into the chest 0.4 m after its nearest approach to the throat.
func test_a_round_past_the_throat_into_the_chest_is_refused() -> void:
	var history: PositionHistory = _still(_pose(ROOT, 0.0, MonsterStateId.Id.ROAM, 0.0))
	var eye: Vector3 = Vector3(0.0, 0.4, -46.88)
	var aim: Vector3 = Vector3(0.36, 0.7, -40.88)
	_assert_verdict(history, eye, aim, HitValidator.Verdict.WRONG_ZONE)


## 29 m out the first flight step ends just short of where the round passes
## nearest the howling throat; it goes into the head, or the chest, early in
## the next step and never into the throat.
func test_a_step_ending_short_of_the_throat_changes_nothing() -> void:
	var history: PositionHistory = _still(_pose(ROOT, 0.0, MonsterStateId.Id.HOWL, HOWL_SECONDS))
	var head_eye: Vector3 = Vector3(0.0, 0.4, -11.68)
	var head_aim: Vector3 = Vector3(-0.18, 1.219951, -40.67488)
	_assert_verdict(history, head_eye, head_aim, HitValidator.Verdict.WRONG_ZONE, "the head")
	var chest_eye: Vector3 = Vector3(-14.5, 0.4, -65.79474)
	var chest_aim: Vector3 = Vector3(0.157591, 0.770032, -40.76704)
	_assert_verdict(history, chest_eye, chest_aim, HitValidator.Verdict.WRONG_ZONE, "the chest")


## Square to a running monster, a round just behind its throat goes through
## its chest first in the rewound pose. Where the shooter saw it may have
## stood up to the velocity slack further back along the run, which would
## put the throat first, so the claim stands; the same shot at the same pose
## standing still is refused.
func test_a_running_monsters_motion_widens_the_shift_along_its_run() -> void:
	var yaw: float = MonsterMotor.yaw_of(Vector3.RIGHT)
	var rewound: float = NOW - FIRE_AGE - POSE_AGE
	var pose: Array = _pose(_run_root(rewound), yaw, MonsterStateId.Id.ROAM, 0.0)
	var throat: Vector3 = _centre(pose, THROAT)
	var aim: Vector3 = throat + Vector3.LEFT * BEHIND_THROAT
	var eye: Vector3 = aim + Vector3.BACK * SIDE_ON
	_assert_verdict(_running(yaw), eye, aim, HitValidator.Verdict.ACCEPTED, "running")
	_assert_verdict(_still(pose), eye, aim, HitValidator.Verdict.WRONG_ZONE, "standing")


## Centres (canonical) and radii of the monster with its root at `root`,
## facing `yaw`, `seconds` into `state`.
func _pose(root: Vector3, yaw: float, state: int, seconds: float) -> Array:
	var centres: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	MonsterPose.apply(_arch, state, seconds, 0, Vector3.ZERO, 0.0, centres, radii)
	var placed: Transform3D = Transform3D(Basis(Vector3.UP, yaw), root)
	for index: int in centres.size():
		centres[index] = placed * centres[index]
	return [centres, radii]


## Where to stand to fire through `then` from the side of `first`, along a
## line `degrees` off the one through both.
func _past(first: Vector3, then: Vector3, degrees: float) -> Vector3:
	var axis: Vector3 = first.direction_to(then)
	var square: Vector3 = axis.cross(Vector3.RIGHT).normalized()
	var angle: float = deg_to_rad(degrees)
	return then - (axis * cos(angle) + square * sin(angle)) * STAND_OFF


func _centre(pose: Array, channel: int) -> Vector3:
	return (pose[0] as PackedVector3Array)[channel]


func _still(pose: Array) -> PositionHistory:
	var history: PositionHistory = PositionHistory.new(
		ZONES.size(), SETTINGS.history_capacity(TICKS_PER_SECOND)
	)
	for index: int in TICKS_PER_SECOND + 1:
		history.record(NOW - (TICKS_PER_SECOND - index) * TICK, pose[0], pose[1])
	return history


func _run_root(time: float) -> Vector3:
	return RUN_ROOT + Vector3.RIGHT * RUN_SPEED * (time - NOW)


func _running(yaw: float) -> PositionHistory:
	var history: PositionHistory = PositionHistory.new(
		ZONES.size(), SETTINGS.history_capacity(TICKS_PER_SECOND)
	)
	for index: int in TICKS_PER_SECOND + 1:
		var stamp: float = NOW - (TICKS_PER_SECOND - index) * TICK
		var pose: Array = _pose(_run_root(stamp), yaw, MonsterStateId.Id.ROAM, 0.0)
		history.record(stamp, pose[0], pose[1])
	return history


func _assert_verdict(
	history: PositionHistory, eye: Vector3, aim: Vector3, expected: HitValidator.Verdict,
	text: String = "",
) -> HitValidator.Judgement:
	var context: ClaimContext = ClaimContext.new()
	context.peer_id = SHOOTER
	context.target = _target
	context.zone = ZONES[THROAT]
	context.shot = Shot.create(eye, eye.direction_to(aim), NOW - FIRE_AGE, RIFLE, SHOOTER)
	context.now = NOW
	context.pose_age = POSE_AGE
	context.history = history
	context.settings = SETTINGS
	context.has_shooter = true
	var judgement: HitValidator.Judgement = RewindCheck.check(
		context, WorldOrigin.to_local(context.shot.origin)
	)
	var names: Array = HitValidator.Verdict.keys()
	assert_eq(names[judgement.verdict], names[expected], text)
	return judgement
