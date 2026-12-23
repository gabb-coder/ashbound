class_name YieldState
extends MonsterState
## YIELD: it has had enough. It hunts nobody and heeds nothing it hears or
## sees: it walks home at yield_speed, head low and lame, to a spot of its
## own within yield_rest_radius of its den, and lies down there (aux
## YIELD_LYING, told to every peer); with no way home it lies down where it
## is. It can still be hurt and killed. A hit that would stagger it does, and
## then it goes on home: that it gave up is kept on the monster
## (Monster.has_given_up), which MonsterState._resume reads.
##
## It gives up when a hit leaves it at or below yield_health_share of its
## health (yield_health_share_alone while there is one player to face), which
## throws it in a heavy stagger whatever its poise. Sent here unhurt, it goes
## home the same way. Only who called it in the first place can rouse it.

## The angle between one animal's resting place and the next one's round the
## den, by network id, radians: the golden angle, so packmates lie apart.
const APART: float = 2.399963

## Where it means to lie, canonical.
var _bed: Vector3 = Vector3.INF
var _lying: bool = false


## Whether this tick's hits (the HIT percepts) are where the monster gives
## up; if so it is thrown in a heavy stagger along the last of them.
static func react(brain: MonsterBrain) -> bool:
	var monster: Monster = brain.monster
	var hit: Percept = null
	for percept: Percept in brain.percepts:
		if percept.kind == Percept.Kind.HIT:
			hit = percept
	if hit == null or monster.has_given_up() or not _has_had_enough(brain):
		return false
	monster.give_up()
	StaggerState.knock(brain, hit.direction, MonsterStateId.STAGGER_HEAVY)
	return true


func enter(brain: MonsterBrain) -> void:
	brain.coordinator.leave_engagement(brain.id)
	brain.quarry = 0
	_lying = brain.monster.state_aux == MonsterStateId.YIELD_LYING
	_bed = _bed_of(brain)


func tick(brain: MonsterBrain, delta: float) -> void:
	if _lying:
		brain.steering.drive(Vector3.ZERO, brain.monster.motor.facing, delta, 0.0)
		return
	var arrived: bool = brain.steering.move_to(_bed, brain.archetype.yield_speed, delta)
	if arrived or not brain.steering.follower.has_way():
		_lying = true
		brain.restate(Vector3.ZERO, MonsterStateId.YIELD_LYING)


static func _has_had_enough(brain: MonsterBrain) -> bool:
	var archetype: MonsterArchetype = brain.archetype
	var share: float = archetype.yield_health_share
	if brain.faces_one_player():
		share = archetype.yield_health_share_alone
	return brain.monster.damageable.health <= archetype.max_health * share


## The ground it lies down on: its own place round the den, or the den.
func _bed_of(brain: MonsterBrain) -> Vector3:
	var bearing: float = fposmod(float(brain.id % 1024) * APART, TAU)
	var out: Vector3 = Vector3(sin(bearing), 0.0, cos(bearing)) * brain.archetype.yield_rest_radius
	var ground: Vector3 = brain.steering.ground_point(brain.home + out)
	return ground if ground.is_finite() else brain.home
