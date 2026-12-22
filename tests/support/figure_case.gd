class_name FigureCase
extends SightCase
## Shared by the tests of a monster's drawn body (host, offline): a monster
## on dirt that only goes where the test drives it, watched every frame, and
## where its bones are.

const DIRT: SurfaceMaterial = preload("res://src/world/surfaces/dirt.tres")
const WALK: Vector3 = Vector3(0.0, 0.0, -1.4)
const RUN: Vector3 = Vector3(0.0, 0.0, -6.0)

## Every paw that landed: [canonical place, surface, speed, pose time].
var _landings: Array[Array] = []


func before_each() -> void:
	super.before_each()
	(_world.get_child(0) as Node).set_meta(&"surface", DIRT)
	_landings = []


## A monster standing still that only does what the test tells it to.
func _still() -> Monster:
	var monster: Monster = _monster()
	monster.get_node(^"Brain").process_mode = Node.PROCESS_MODE_DISABLED
	_figure(monster).paw_landed.connect(
		func(at: Vector3, surface: SurfaceMaterial, speed: float) -> void:
			_landings.append([at, surface, speed, monster.pose_time]))
	return monster


func _figure(monster: Monster) -> MonsterFigure:
	return monster.get_node(^"Figure") as MonsterFigure


## Drives `monster` at `velocity`, turning `turn` rad/s, for `seconds`,
## calling `each` every frame.
func _drive(
	monster: Monster, velocity: Vector3, seconds: float,
	each: Callable = func() -> void: pass, turn: float = 0.0
) -> void:
	for tick: int in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		var delta: float = get_physics_process_delta_time()
		if turn != 0.0:
			monster.rotation.y += turn * delta
			monster.motor.facing = monster.rotation.y
		monster.drive(velocity, monster.motor.facing, delta)
		await get_tree().process_frame
		each.call()


func _bone(monster: Monster, bone: int) -> Transform3D:
	var skeleton: Skeleton3D = _figure(monster).find_children("*", "Skeleton3D", true, false)[0]
	return skeleton.get_bone_pose(bone)


## How far the farthest paw is from under its corner of the body, m, across
## the ground.
func _worst_paw(monster: Monster) -> float:
	var paws: MonsterPaws = _figure(monster).legs.paws
	var worst: float = 0.0
	for leg: int in MonsterGait.LEGS:
		var off: Vector3 = (
			WorldOrigin.to_local(paws.position_of(leg)) - paws.root * paws.home_of(leg)
		)
		worst = maxf(worst, Vector2(off.x, off.z).length())
	return worst
