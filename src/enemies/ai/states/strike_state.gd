class_name StrikeState
extends MonsterState
## STRIKE: the attack itself (aux: the attack's index; param: the way it was
## locked to at the commit, a flat unit vector). The body travels that way
## exactly as the attack authors it, a sine from rest to rest of
## travel_distance over travel_seconds (MonsterMotor.lunge_distance), through
## Monster.travel; it stops short once its bite reaches a player as this host
## draws them (StrikeJudge.touches), and move_and_slide stops it at the
## world. Body and head keep the commit's lock.
##
## In the first tick whose pose stamp reaches contact_at into it the jaws
## close: the bite (its sphere round where BiteReach puts the jaws at the
## contact, with the root where this tick's move left it, and the head it
## bites from) goes to its EnemySync's StrikeJudge, which settles whom it
## caught. When the travel is over it recovers (RECOVER, aux the attack,
## param the way it struck).

var _index: int = -1
var _attack: MonsterAttack
var _direction: Vector3 = Vector3.FORWARD
## When it began, the pose stamp's clock (now()).
var _started: float = 0.0
## How far the travel has carried it so far, as authored, m.
var _travelled: float = 0.0
## Whether its bite reached someone (it travels no further), and whether
## the jaws have closed.
var _met: bool = false
var _bitten: bool = false


func enter(brain: MonsterBrain) -> void:
	var monster: Monster = brain.monster
	_index = monster.state_aux
	_attack = brain.archetype.get_attack(_index)
	_direction = Vector3(monster.state_param.x, 0.0, monster.state_param.z)
	if _direction.is_zero_approx():
		_direction = MonsterMotor.forward_of(monster.motor.facing)
	_direction = _direction.normalized()
	_started = monster.state_started_at
	_travelled = 0.0
	_met = false
	_bitten = false


func tick(brain: MonsterBrain, delta: float) -> void:
	if _attack == null:
		brain.go(MonsterStateId.Id.RECOVER, _direction, MonsterStateId.RECOVER_CALLED_OFF)
		return
	var monster: Monster = brain.monster
	var into: float = brain.now() - _started
	var judge: StrikeJudge = _judge(monster)
	if not _met and judge != null:
		var jaws: Vector3 = BiteReach.centre(
			brain.archetype, _index, monster.get_world_position(), monster.motor.facing,
			monster.head_yaw, _direction, maxf(into - delta, 0.0), monster.tilt
		)
		var capsule: float = brain.archetype.victim_capsule_radius
		_met = judge.touches(jaws, _attack.bite_radius, capsule)
	var speed: float = 0.0
	if not _met and delta > 0.0:
		var goes_to: float = MonsterMotor.lunge_distance(_attack, into)
		speed = maxf(goes_to - _travelled, 0.0) / delta
		_travelled = goes_to
	brain.steering.travel(_direction * speed, delta)
	if not _bitten and into >= _attack.contact_at:
		_bite(brain, judge)
	if into >= _attack.travel_seconds:
		brain.go(MonsterStateId.Id.RECOVER, _direction, _index)


## The head is the strike's: held as the commit left it.
func holds_head(_brain: MonsterBrain) -> bool:
	return true


## Whether its bite reached someone and it travels no further.
func has_met() -> bool:
	return _met


## The jaws close: the bite goes to the judge, as the body stands now.
func _bite(brain: MonsterBrain, judge: StrikeJudge) -> void:
	_bitten = true
	if judge == null:
		return
	var monster: Monster = brain.monster
	var archetype: MonsterArchetype = brain.archetype
	var root: Vector3 = monster.get_world_position()
	var facing: float = monster.motor.facing
	var contact: float = _attack.contact_at
	var head: Vector3 = BiteReach.head(
		archetype, _index, root, facing, monster.head_yaw, _direction, contact, monster.tilt
	)
	var centre: Vector3 = BiteReach.centre(
		archetype, _index, root, facing, monster.head_yaw, _direction, contact, monster.tilt
	)
	judge.queue(monster, _attack, _started + contact, centre, _attack.bite_radius, head)


static func _judge(monster: Monster) -> StrikeJudge:
	var sync: EnemySync = monster.sync if monster.sync != null else Combat.enemies
	return sync.strike_judge if sync != null else null
