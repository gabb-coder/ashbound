class_name YieldState
extends MonsterState
## YIELD: it has had enough. It hunts nobody and heeds nothing it hears or
## sees: it walks home at yield_speed, head low and lame, to its den's bed, or
## a spot of its own within yield_rest_radius of the den, and lies down (aux
## YIELD_LYING, told to every peer); with no way home it lies down where it
## is. It can still be hurt and killed. A hit that would stagger it does, and
## then it goes on home: that it gave up is kept on the monster
## (Monster.has_given_up), which MonsterState._resume reads.
##
## It gives up when a hit leaves it at or below yield_health_share of its
## health (yield_health_share_alone while there is one player to face), which
## throws it in a heavy stagger whatever its poise. Sent here unhurt, it goes
## home the same way.
##
## Only who called it in the first place can rouse it (rouse). Walking home it
## turns back at once; lying it first gets up (aux YIELD_RISING), which takes
## get_up_seconds, and is itself again from the start of that. Down on the
## ground, lying or getting up, no hit staggers it; one that is beaten again
## as it gets up goes home once it is up.

## The angle between one animal's resting place and the next one's round the
## den, by network id, radians: the golden angle, so packmates lie apart.
const APART: float = 2.399963

## Where it means to lie, canonical.
var _bed: Vector3 = Vector3.INF


## Host: `monster`, which has given up, goes to look into `point` (canonical)
## as into a threat, once it has got up if it is lying. Returns whether it
## could be roused now: not while it is being knocked about, nor before it is
## all the way down.
static func rouse(monster: Monster, point: Vector3) -> bool:
	if monster.state != MonsterStateId.Id.YIELD:
		return false
	if monster.state_aux == MonsterStateId.YIELD_WALKING:
		monster.set_state(MonsterStateId.Id.INVESTIGATE, point, Percept.Kind.THREAT)
		return true
	var down_for: float = monster.pose_time - monster.state_started_at
	if (
		monster.state_aux != MonsterStateId.YIELD_LYING
		or down_for < monster.archetype.lie_down_seconds
	):
		return false
	monster.set_state(MonsterStateId.Id.YIELD, point, MonsterStateId.YIELD_RISING)
	return true


## Whether `monster` is down on the ground: lying, or getting up.
static func is_down(monster: Monster) -> bool:
	return (
		monster.state == MonsterStateId.Id.YIELD
		and monster.state_aux != MonsterStateId.YIELD_WALKING
	)


## This tick's hits (the HIT percepts) may be where the monster gives up; it
## is then thrown in a heavy stagger along the last of them, unless it is
## down. Returns whether it staggered.
static func react(brain: MonsterBrain) -> bool:
	var monster: Monster = brain.monster
	var hit: Percept = null
	for percept: Percept in brain.percepts:
		if percept.kind == Percept.Kind.HIT:
			hit = percept
	if hit == null or monster.has_given_up() or not _has_had_enough(brain):
		return false
	monster.give_up()
	if is_down(monster):
		return false
	StaggerState.knock(brain, hit.direction, MonsterStateId.STAGGER_HEAVY)
	return true


func enter(brain: MonsterBrain) -> void:
	brain.coordinator.leave_engagement(brain.id)
	brain.quarry = 0
	_bed = _bed_of(brain)


func tick(brain: MonsterBrain, delta: float) -> void:
	var monster: Monster = brain.monster
	if is_down(monster):
		brain.steering.drive(Vector3.ZERO, monster.motor.facing, delta, 0.0)
		var up_at: float = monster.state_started_at + brain.archetype.get_up_seconds
		if monster.state_aux == MonsterStateId.YIELD_RISING and brain.now() >= up_at:
			_be_up(brain)
		return
	var arrived: bool = brain.steering.move_to(_bed, brain.archetype.yield_speed, delta)
	if arrived or not brain.steering.follower.has_way():
		brain.restate(Vector3.ZERO, MonsterStateId.YIELD_LYING)


## It is on its feet again: off to what roused it, or home if it was beaten
## again on the way up.
func _be_up(brain: MonsterBrain) -> void:
	if brain.monster.has_given_up():
		brain.go(MonsterStateId.Id.YIELD)
	else:
		brain.go(MonsterStateId.Id.INVESTIGATE, brain.monster.state_param, Percept.Kind.THREAT)


static func _has_had_enough(brain: MonsterBrain) -> bool:
	var archetype: MonsterArchetype = brain.archetype
	var share: float = archetype.yield_health_share
	if brain.faces_one_player():
		share = archetype.yield_health_share_alone
	return brain.monster.damageable.health <= archetype.max_health * share


## The ground it lies down on: its den's bed (MonsterPacks.bed_of), else its
## own place round the den, or the den.
func _bed_of(brain: MonsterBrain) -> Vector3:
	if brain.bed.is_finite():
		return brain.steering.ground_point(brain.bed)
	var bearing: float = fposmod(float(brain.id % 1024) * APART, TAU)
	var out: Vector3 = Vector3(sin(bearing), 0.0, cos(bearing)) * brain.archetype.yield_rest_radius
	var ground: Vector3 = brain.steering.ground_point(brain.home + out)
	return ground if ground.is_finite() else brain.home
