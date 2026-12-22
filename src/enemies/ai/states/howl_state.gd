class_name HowlState
extends MonsterState
## HOWL: planted, it howls for howl_seconds at the player it spotted
## (brain.quarry), and its pack's coordinator notes the howl, so the pack
## howls at most once in howl_cooldown; then it hunts that player while its
## Perception still remembers them, else moves on as after an attack
## (MonsterState._resume). The howl's sound comes with the monster's sounds.

## When it stops, now().
var _until: float = INF


func enter(brain: MonsterBrain) -> void:
	_until = brain.now() + brain.archetype.howl_seconds
	brain.coordinator.note_howl(brain.now())


func tick(brain: MonsterBrain, _delta: float) -> void:
	if brain.now() >= _until:
		_resume(brain)


func look_target(brain: MonsterBrain) -> Vector3:
	var memory: PlayerMemory = brain.perception.memory_of(brain.quarry)
	return memory.position_at(brain.perception.now()) if memory != null else Vector3.INF
