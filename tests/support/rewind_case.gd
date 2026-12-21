class_name RewindCase
extends GutTest
## Shared by the RewindCheck tests: a target with a body (channel 0) and a
## head (channel 1), shot at from the origin with the rifle and judged
## against synthetic histories built here.

const SETTINGS: LagCompensationSettings = preload("res://src/net/default_lag_compensation.tres")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
const SHOOTER: int = 7
const TICKS_PER_SECOND: int = 60
const TICK: float = 1.0 / TICKS_PER_SECOND
## How far back a full history reaches: the 71 entries a 60 Hz ring holds, s.
const FULL_HISTORY: float = 70.0 * TICK
## Host session time when claims are judged, s.
const NOW: float = 100.0
const EYE: Vector3 = Vector3(0.0, 1.6, 0.0)
const BODY_OFFSET: Vector3 = Vector3(0.0, 1.0, 0.0)
const HEAD_OFFSET: Vector3 = Vector3(0.0, 1.75, 0.0)
const BODY_RADIUS: float = 0.5
const HEAD_RADIUS: float = 0.2
const DISTANCE: float = 12.0
## A target this far away is met just after the start of the second flight
## step, so the pose sampled for that step is the one the round met, m.
const STEP_START_DISTANCE: float = 14.8
const WALK_SPEED: float = 4.0
const LUNGE_SPEED: float = 6.3
## A client's pose age: its view delay plus one tick, s.
const POSE_AGE: float = 0.25
## How long before NOW an ordinary claim's round was fired, s.
const CLAIM_AGE: float = 0.3

var _target: Damageable
var _body: Hitbox
var _head: Hitbox


func before_each() -> void:
	WorldOrigin.reset()
	var root: Node3D = Node3D.new()
	_target = Damageable.new()
	root.add_child(_target)
	_body = _hitbox(&"body", 1.0, BODY_RADIUS, BODY_OFFSET)
	_head = _hitbox(&"head", 2.0, HEAD_RADIUS, HEAD_OFFSET)
	root.add_child(_body)
	root.add_child(_head)
	add_child_autofree(root)


func after_each() -> void:
	WorldOrigin.reset()


func _hitbox(zone: StringName, multiplier: float, radius: float, at: Vector3) -> Hitbox:
	var hitbox: Hitbox = Hitbox.new()
	hitbox.damageable = _target
	hitbox.zone = zone
	hitbox.damage_multiplier = multiplier
	hitbox.radius = radius
	hitbox.position = at
	return hitbox


## Where the walking target's root was at `time`: crossing in front of the
## shooter along +x, canonical.
func _root_at(time: float, speed: float, distance: float = DISTANCE) -> Vector3:
	return Vector3(speed * (time - NOW), 0.0, -distance)


## A history of the target walking at `speed`, `distance` away, recorded
## `rate` times a second from `from` to NOW.
func _moving(
	speed: float, rate: float = TICKS_PER_SECOND, from: float = NOW - FULL_HISTORY,
	distance: float = DISTANCE,
) -> PositionHistory:
	var history: PositionHistory = PositionHistory.new(2, SETTINGS.history_capacity(TICKS_PER_SECOND))
	var count: int = roundi((NOW - from) * rate)
	for index: int in count + 1:
		var stamp: float = NOW - (count - index) / rate
		var root: Vector3 = _root_at(stamp, speed, distance)
		history.record(
			stamp,
			PackedVector3Array([root + BODY_OFFSET, root + HEAD_OFFSET]),
			PackedFloat32Array([BODY_RADIUS, HEAD_RADIUS]),
		)
	return history


## A second's history of things standing still at `points` with `radii`.
func _still(points: PackedVector3Array, radii: PackedFloat32Array) -> PositionHistory:
	var capacity: int = SETTINGS.history_capacity(TICKS_PER_SECOND)
	var history: PositionHistory = PositionHistory.new(points.size(), capacity)
	for index: int in TICKS_PER_SECOND + 1:
		history.record(NOW - (TICKS_PER_SECOND - index) * TICK, points, radii)
	return history


## The head as a client with `pose_age` drew it when a round fired at `fired`
## got there.
func _drawn_head(
	fired: float, pose_age: float, speed: float, distance: float = DISTANCE
) -> Vector3:
	var flight: float = distance / RIFLE.muzzle_velocity
	return _root_at(fired + flight - pose_age, speed, distance) + HEAD_OFFSET


func _context(
	history: PositionHistory, aim: Vector3, fired: float, pose_age: float = POSE_AGE,
	zone: StringName = &"head",
) -> ClaimContext:
	var context: ClaimContext = ClaimContext.new()
	context.peer_id = SHOOTER
	context.target = _target
	context.zone = zone
	context.shot = Shot.create(EYE, EYE.direction_to(aim), fired, RIFLE, SHOOTER)
	context.now = NOW
	context.pose_age = pose_age
	context.history = history
	context.settings = SETTINGS
	context.shooter_position = Vector3.ZERO
	context.has_shooter = true
	return context


func _check(context: ClaimContext) -> HitValidator.Judgement:
	return RewindCheck.check(context, WorldOrigin.to_local(context.shot.origin))


func _assert_verdict(
	context: ClaimContext, expected: HitValidator.Verdict, text: String = ""
) -> HitValidator.Judgement:
	var judgement: HitValidator.Judgement = _check(context)
	var names: Array = HitValidator.Verdict.keys()
	assert_eq(names[judgement.verdict], names[expected], text)
	return judgement


## The target's head on the line of fire and its body well below it.
func _head_on_the_line() -> PositionHistory:
	var head: Vector3 = Vector3(0.0, 1.6, -DISTANCE)
	return _still(
		PackedVector3Array([Vector3(0.0, 0.4, -DISTANCE), head]),
		PackedFloat32Array([BODY_RADIUS, HEAD_RADIUS]),
	)


func _mover_at(point: Vector3) -> PositionHistory:
	return _still(PackedVector3Array([point]), PackedFloat32Array([0.4]))


func _add_wall(distance: float) -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(6.0, 6.0, 0.5)
	shape.shape = box
	wall.add_child(shape)
	wall.collision_layer = PhysicsLayers.WORLD
	wall.position = Vector3(0.0, 1.0, -distance)
	add_child_autofree(wall)
	await wait_physics_frames(2)
