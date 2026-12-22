class_name MonsterView
extends RefCounted
## Where a monster is drawn this frame, between physics ticks, so it moves
## smoothly at any refresh rate. On the host it runs from the last tick's
## place to this tick's; on a client it is sampled from the host's snapshots
## at the moment being drawn, which is within a tick of where the replica's
## hitboxes stand.

## Canonical, m.
var position: Vector3 = Vector3.ZERO
## Which way the body and (from the body) the head face, radians.
var yaw: float = 0.0
var head_yaw: float = 0.0
## The host moment drawn, session s: a state's own time is this less its
## start.
var time: float = 0.0

var _monster: Monster
## The host's last two ticks: [canonical position, yaw, head yaw, pose time].
var _before: Array = []
var _after: Array = []


func _init(monster: Monster) -> void:
	_monster = monster


## Host: call once each physics tick, after the monster has moved. One moved
## further than `teleport` m in a tick was put there, and is drawn there at
## once.
func capture(teleport: float) -> void:
	if _monster.is_replica:
		return
	var from: Array = _after
	_after = [
		_monster.get_world_position(), _monster.global_rotation.y,
		_monster.head_yaw, _monster.pose_time,
	]
	var put: bool = from.is_empty()
	if not put:
		put = (_after[0] as Vector3).distance_to(from[0] as Vector3) > teleport
	_before = _after if put else from


## Works out where to draw it now. False when there is nowhere yet, or it is
## hidden.
func refresh() -> bool:
	if not _monster.is_visible_in_tree() or not is_finite(_monster.pose_time):
		return false
	return _refresh_replica() if _monster.is_replica else _refresh_host()


## How far into its state it is drawn, s.
func state_time() -> float:
	return maxf(time - _monster.state_started_at, 0.0)


func _refresh_host() -> bool:
	if _after.is_empty():
		capture(INF)
	var share: float = Engine.get_physics_interpolation_fraction()
	position = (_before[0] as Vector3).lerp(_after[0] as Vector3, share)
	yaw = lerp_angle(_before[1] as float, _after[1] as float, share)
	head_yaw = lerp_angle(_before[2] as float, _after[2] as float, share)
	time = lerpf(_before[3] as float, _after[3] as float, share)
	return true


func _refresh_replica() -> bool:
	var motion: ReplicatedMotion = _monster.motion
	var moment: float = motion.stream.render_view_time()
	var drawn: Dictionary = motion.sample_at(moment)
	if drawn.is_empty():
		return false
	position = drawn[ReplicatedMotion.POSITION]
	yaw = drawn[ReplicatedMotion.YAW]
	head_yaw = drawn[ReplicatedMotion.AUX]
	time = moment
	return true
