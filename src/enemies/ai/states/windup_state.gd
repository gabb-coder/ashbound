class_name WindupState
extends MonsterState
## WINDUP: the telegraph before an attack (aux: the attack's index in the
## archetype's attacks; param: the way to the victim as it began, a flat unit
## vector). HUNT begins it (begin) with a token from its pack's coordinator
## on the player it hunts, who becomes the victim; the coordinator is told at
## once, so the token counts as used from this tick (the windup gap, the
## pack's max_windups, the attack_cooldown afterwards).
##
## Until the attack's commit_at it brakes to a stand through Monster.drive at
## the archetype's own braking, and turns body and head towards the victim as
## its Perception draws them, the body no faster than windup_turn_rate. At
## the commit the way it will strike is locked: towards where the victim is
## drawn, led by lead_seconds of the velocity they are seen moving at, but
## never more than max_side_slip off the way the body faces. Body and head
## then freeze. At windup_seconds it strikes (STRIKE, param that way, aux the
## attack).
##
## Before the commit it gives up: back to HUNT, its token given back, once
## the victim is drawn further than the attack's abort_range from its root
## (to their capsule); to RECOVER (aux RECOVER_CALLED_OFF) once it last saw
## them not up, or no longer remembers them. After the commit nothing changes
## the strike. Hits are the brain's (StaggerState.react, before this ticks).

var _index: int = -1
var _attack: MonsterAttack
var _peer: int = 0
## When it commits and when it strikes, the pose stamp's clock (now()).
var _commit_time: float = INF
var _strike_time: float = INF
var _locked: bool = false
## Where it draws the victim, canonical, as of its last tick before the
## commit; and the way it will strike, a flat unit vector.
var _target: Vector3 = Vector3.INF
var _direction: Vector3 = Vector3.FORWARD


## Begins attack `index` (into the archetype's attacks) on player `peer`, whom
## `brain`'s Perception remembers. Returns whether it began.
static func begin(brain: MonsterBrain, index: int, peer: int) -> bool:
	var memory: PlayerMemory = brain.perception.memory_of(peer)
	if memory == null or brain.archetype.get_attack(index) == null:
		return false
	brain.quarry = peer
	var towards: Vector3 = memory.position_at(brain.perception.now()) - brain.position
	towards.y = 0.0
	if towards.is_zero_approx():
		towards = MonsterMotor.forward_of(brain.monster.motor.facing)
	brain.go(MonsterStateId.Id.WINDUP, towards.normalized(), index)
	return true


func enter(brain: MonsterBrain) -> void:
	var monster: Monster = brain.monster
	_index = monster.state_aux
	_attack = brain.archetype.get_attack(_index)
	_peer = brain.quarry
	var started: float = monster.state_started_at
	_commit_time = started + _attack.commit_at if _attack != null else INF
	_strike_time = started + _attack.windup_seconds if _attack != null else INF
	_locked = false
	_target = Vector3.INF
	_direction = monster.state_param
	brain.coordinator.update_member(
		brain.id, brain.position, monster.motor.facing, MonsterStateId.Id.WINDUP, brain.now()
	)


func tick(brain: MonsterBrain, delta: float) -> void:
	if _attack == null:
		brain.go(MonsterStateId.Id.HUNT, Vector3.ZERO, _peer)
		return
	var now: float = brain.now()
	if not _locked:
		var memory: PlayerMemory = brain.perception.memory_of(_peer)
		if memory == null or memory.seen_condition != PlayerCondition.Kind.ALIVE:
			brain.go(MonsterStateId.Id.RECOVER, Vector3.ZERO, MonsterStateId.RECOVER_CALLED_OFF)
			return
		_target = memory.position_at(brain.perception.now())
		var off: Vector3 = _target - brain.position
		var apart: float = Vector2(off.x, off.z).length() - brain.archetype.victim_capsule_radius
		if apart > _attack.abort_range:
			brain.coordinator.release_token(brain.id, now)
			brain.go(MonsterStateId.Id.HUNT, Vector3.ZERO, _peer)
			return
		if now < _commit_time:
			var turn_cap: float = brain.archetype.windup_turn_rate
			brain.steering.drive(Vector3.ZERO, brain.steering.yaw_to(_target), delta, turn_cap)
			brain.steering.turn_head_to(_target, delta)
			return
		_commit(brain, memory)
	if now >= _strike_time:
		brain.go(MonsterStateId.Id.STRIKE, _direction, _index)
		return
	brain.steering.drive(Vector3.ZERO, brain.monster.motor.facing, delta, 0.0)


func look_target(_brain: MonsterBrain) -> Vector3:
	return _target


## The head is the windup's: towards the victim until the commit, then held.
func holds_head(_brain: MonsterBrain) -> bool:
	return true


## Whether it has committed: the way it strikes is locked.
func is_locked() -> bool:
	return _locked


## The way it will strike, a flat unit vector: locked from the commit.
func direction() -> Vector3:
	return _direction


func _commit(brain: MonsterBrain, memory: PlayerMemory) -> void:
	_locked = true
	var aim: Vector3 = _target
	if memory.visible:
		aim += Vector3(memory.seen_velocity.x, 0.0, memory.seen_velocity.z) * _attack.lead_seconds
	var facing: float = brain.monster.motor.facing
	var slip: float = deg_to_rad(brain.archetype.max_side_slip)
	var off: float = clampf(angle_difference(facing, brain.steering.yaw_to(aim)), -slip, slip)
	_direction = MonsterMotor.forward_of(facing + off)
