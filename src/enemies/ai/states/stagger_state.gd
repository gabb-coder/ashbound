class_name StaggerState
extends MonsterState
## STAGGER: knocked out of what it was doing by a hit (aux STAGGER_LIGHT or
## STAGGER_HEAVY; param the way the round was going, in the root's space,
## which MonsterPose rocks the head along). Its token goes back to its pack's
## coordinator as it begins, cut short: an attack it stops before its STRIKE
## starts no attack_cooldown, so it may attack again while it is immune.
##
## Light, from a hit on the archetype's light_stagger_zone that struck a
## WINDUP before its commit, whether or not it broke the poise too (the
## design's precedence: the telegraph's own answer to aimed fire):
## light_stagger_seconds, the body braking where it stands without turning.
## Heavy, from any other hit that breaks the poise, in any state:
## heavy_stagger_seconds, the body thrown heavy_stagger_slide along the hit
## as a sine from rest to rest over the stagger (Monster.travel), on top of
## the travel it had, which it brakes away at the archetype's braking.
## Afterwards it hunts again, or goes on home if it has given up
## (MonsterState._resume), and no stagger of any
## kind can follow for stagger_immunity_seconds (MonsterPoise). Damage lands
## all the while: only the knocking about stops.

var _heavy: bool = false
var _seconds: float = 0.0
## When it began, the pose stamp's clock (now()).
var _started: float = 0.0
## The way the heavy slide goes, canonical (flat, unit), and how far it has
## gone so far, as authored, m.
var _away: Vector3 = Vector3.ZERO
var _slid: float = 0.0
## The body's own travel as it was staggered, braking away, m/s.
var _carried: Vector3 = Vector3.ZERO


## The brain's answer to this tick's hits (brain.percepts): each takes poise
## (MonsterPoise.take). A hit on light_stagger_zone that struck its WINDUP
## before the commit, while it may be staggered, staggers it lightly, even if
## it broke the poise; any other hit that breaks the poise, heavily, which
## outweighs a light one in the same tick. When a hit struck is the percept's met_at, the
## moment whose pose the round met (a claim, rewound), which must lie in the
## windup before its commit, so a remote player's interrupt does not hang
## on their latency; with none, its time, the tick it came in, whose rounds
## meet the pose the tick before set, before the commit. Returns whether it
## staggered.
static func react(brain: MonsterBrain) -> bool:
	var now: float = brain.now()
	var kind: int = -1
	var direction: Vector3 = Vector3.ZERO
	for percept: Percept in brain.percepts:
		if percept.kind != Percept.Kind.HIT:
			continue
		var light: bool = _staggers_lightly(brain, percept, now)
		if brain.poise.take(percept.amount, percept.zone, now) and not light:
			kind = MonsterStateId.STAGGER_HEAVY
			direction = percept.direction
		elif light and kind < 0:
			kind = MonsterStateId.STAGGER_LIGHT
			direction = percept.direction
	if kind < 0:
		return false
	knock(brain, direction, kind)
	return true


## Staggers it (STAGGER_LIGHT or STAGGER_HEAVY) from a round that was going
## `direction` (canonical), whatever its poise.
static func knock(brain: MonsterBrain, direction: Vector3, kind: int) -> void:
	var facing: float = brain.monster.motor.facing
	brain.go(MonsterStateId.Id.STAGGER, direction.rotated(Vector3.UP, -facing), kind)


func enter(brain: MonsterBrain) -> void:
	var monster: Monster = brain.monster
	var archetype: MonsterArchetype = brain.archetype
	_heavy = monster.state_aux == MonsterStateId.STAGGER_HEAVY
	_seconds = archetype.heavy_stagger_seconds if _heavy else archetype.light_stagger_seconds
	_started = monster.state_started_at
	brain.poise.staggered(_started + _seconds)
	brain.coordinator.release_token(brain.id, brain.now(), true)
	var away: Vector3 = monster.state_param.rotated(Vector3.UP, monster.motor.facing)
	away.y = 0.0
	_away = away.normalized() if not away.is_zero_approx() else Vector3.ZERO
	_slid = 0.0
	_carried = Vector3(monster.velocity.x, 0.0, monster.velocity.z)


func tick(brain: MonsterBrain, delta: float) -> void:
	var into: float = brain.now() - _started
	var facing: float = brain.monster.motor.facing
	if _heavy and delta > 0.0:
		var before: Vector3 = _carried
		_carried = _carried.move_toward(Vector3.ZERO, brain.archetype.braking * delta)
		var slide_to: float = MonsterMotor.sine_distance(
			brain.archetype.heavy_stagger_slide, _seconds, into
		)
		var slide: Vector3 = _away * maxf(slide_to - _slid, 0.0) / delta
		_slid = slide_to
		brain.steering.travel((before + _carried) * 0.5 + slide, delta)
	else:
		brain.steering.drive(Vector3.ZERO, facing, delta, 0.0)
	if into >= _seconds:
		_resume(brain)


static func _staggers_lightly(brain: MonsterBrain, percept: Percept, now: float) -> bool:
	var monster: Monster = brain.monster
	if monster.state != MonsterStateId.Id.WINDUP or not brain.poise.may_stagger(now):
		return false
	if percept.zone != brain.archetype.light_stagger_zone:
		return false
	var attack: MonsterAttack = brain.archetype.get_attack(monster.state_aux)
	if attack == null:
		return false
	var commit: float = monster.state_started_at + attack.commit_at
	if not is_finite(percept.met_at):
		return percept.time < commit
	return percept.met_at >= monster.state_started_at and percept.met_at < commit
