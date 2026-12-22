class_name RecoverState
extends MonsterState
## RECOVER: it gathers itself after a strike (aux: the attack's index;
## param: the way it struck) for the attack's recover_seconds, or after a
## windup it called off (aux RECOVER_CALLED_OFF) for the archetype's
## called_off_recover_seconds. Its token goes back to its pack's coordinator
## as it begins, so its attack_cooldown runs from here. It brakes out of the
## strike through Monster.drive, turning towards its quarry as its
## Perception draws them no faster than recover_turn_rate (the forefeet skid
## round), then hunts again (MonsterState._resume).

## When it is done, the pose stamp's clock (now()).
var _until: float = INF


func enter(brain: MonsterBrain) -> void:
	var monster: Monster = brain.monster
	var attack: MonsterAttack = brain.archetype.get_attack(monster.state_aux)
	var seconds: float = (
		attack.recover_seconds if attack != null else brain.archetype.called_off_recover_seconds
	)
	_until = monster.state_started_at + seconds
	brain.coordinator.release_token(brain.id, brain.now())


func tick(brain: MonsterBrain, delta: float) -> void:
	var quarry: Vector3 = look_target(brain)
	var facing: float = brain.monster.motor.facing
	if quarry.is_finite():
		facing = brain.steering.yaw_to(quarry)
	brain.steering.drive(Vector3.ZERO, facing, delta, brain.archetype.recover_turn_rate)
	if brain.now() >= _until:
		_resume(brain)


func look_target(brain: MonsterBrain) -> Vector3:
	var memory: PlayerMemory = brain.perception.memory_of(brain.quarry)
	return memory.position_at(brain.perception.now()) if memory != null else Vector3.INF
