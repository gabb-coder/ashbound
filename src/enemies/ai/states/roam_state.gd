class_name RoamState
extends MonsterState
## ROAM: the pack at rest round its den. The leader (the living packmate with
## the lowest id) wanders to points of the ground within roam_radius of the
## den at roam_speed, pausing roam_pause_min to roam_pause_max s between
## them with its head down, sniffing (param.y = SNIFF_PAUSE, told to every
## peer). Every other member follows the leader: once further than
## follow_leader_max it walks after it until within follow_leader_min, and
## otherwise stands sniffing. One that goes by its ears (pause_sweep) casts its
## head from side to side as it stands. It starts with a pause, so coming back from a
## search it stops to sniff first, then heads home.
##
## It leaves for HOWL (or HUNT, when the pack howled within howl_cooldown) on
## a player it spotted, and for INVESTIGATE on a sound or hit it took in, or
## on a player it grew suspicious of since it began to roam.

## The golden angle, rad; ids are taken modulo SWEEP_WRAP, to keep the sine's
## argument small.
const GOLDEN_ANGLE: float = 2.4
const SWEEP_WRAP: int = 64

var _started: bool = false
var _moving: bool = false
var _goal: Vector3 = Vector3.INF
var _pause_until: float = -INF
## Which way it faced as it stopped, yaw.
var _ahead: float = 0.0
## When it began to roam, on Perception's clock.
var _since: float = -INF


func enter(brain: MonsterBrain) -> void:
	_started = false
	_moving = false
	_goal = Vector3.INF
	_since = brain.perception.now()


## Where it is walking to, canonical; INF while it stands or follows.
func goal() -> Vector3:
	return _goal if _moving else Vector3.INF


func tick(brain: MonsterBrain, delta: float) -> void:
	if _heed(brain, _since):
		return
	if not _started:
		_started = true
		_pause(brain)
	var leader: Monster = brain.pack_leader()
	if leader != brain.monster:
		_follow(brain, leader, delta)
	else:
		_wander(brain, delta)


func _wander(brain: MonsterBrain, delta: float) -> void:
	var archetype: MonsterArchetype = brain.archetype
	if not _moving:
		if brain.now() < _pause_until:
			_stand(brain, delta)
			return
		_goal = brain.steering.random_ground_point(brain.home, archetype.roam_radius, brain.rng)
		_walk(brain)
	var arrived: bool = brain.steering.move_to(_goal, archetype.roam_speed, delta)
	if arrived or not brain.steering.follower.has_way():
		_pause(brain)


func _follow(brain: MonsterBrain, leader: Monster, delta: float) -> void:
	var archetype: MonsterArchetype = brain.archetype
	var leader_at: Vector3 = leader.get_world_position()
	if brain.deciding:
		var off: Vector3 = leader_at - brain.position
		var apart: float = Vector2(off.x, off.z).length()
		if _moving and apart <= archetype.follow_leader_min:
			_pause(brain)
		elif not _moving and apart > archetype.follow_leader_max:
			_walk(brain)
	_goal = Vector3.INF
	if _moving:
		brain.steering.move_to(leader_at, archetype.roam_speed, delta)
	else:
		_stand(brain, delta)


func look_target(brain: MonsterBrain) -> Vector3:
	var archetype: MonsterArchetype = brain.archetype
	if _moving or archetype.pause_sweep <= 0.0:
		return super(brain)
	# So far apart, no two swing together.
	var apart: float = brain.id % SWEEP_WRAP * GOLDEN_ANGLE
	var swing: float = sin(TAU * brain.now() / archetype.pause_sweep_seconds + apart)
	var yaw: float = _ahead + deg_to_rad(archetype.pause_sweep) * swing
	return brain.position + MonsterMotor.forward_of(yaw)


## Its body keeps still under a head that is cast about.
func _stand(brain: MonsterBrain, delta: float) -> void:
	if brain.archetype.pause_sweep > 0.0:
		brain.steering.drive(Vector3.ZERO, _ahead, delta)
	else:
		brain.steering.stand(delta)


## It stops to sniff for a while, head down.
func _pause(brain: MonsterBrain) -> void:
	var archetype: MonsterArchetype = brain.archetype
	_moving = false
	_ahead = brain.monster.motor.facing
	_pause_until = brain.now() + brain.rng.randf_range(
		archetype.roam_pause_min, archetype.roam_pause_max
	)
	if not is_equal_approx(brain.monster.state_param.y, MonsterStateId.SNIFF_PAUSE):
		brain.restate(Vector3(0.0, MonsterStateId.SNIFF_PAUSE, 0.0))


## It sets off, head up.
func _walk(brain: MonsterBrain) -> void:
	_moving = true
	if not brain.monster.state_param.is_zero_approx():
		brain.restate(Vector3.ZERO)
