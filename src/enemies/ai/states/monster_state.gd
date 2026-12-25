class_name MonsterState
extends RefCounted
## One thing a monster's brain can be doing (a MonsterStateId.Id): what it
## does each tick and when it moves on. The host's MonsterBrain runs one at a
## time. It enters a state once the monster is in it, so the state's param
## and aux are the monster's state_param and state_aux by then; it ticks it
## every physics tick after that, and exits it as it moves on.
##
## A state moves on with brain.go(). It moves the body with the brain's
## steering (move_to, stand; drive and travel for the attack's own moves),
## or leaves it alone to brake to a stand. It heeds what it perceives on the
## ticks the brain decides (brain.deciding) and keeps to what it decided in
## between. It acts only on what the brain's Perception holds: never on
## where a player is.


## The state begins; read its param and aux from brain.monster here.
func enter(_brain: MonsterBrain) -> void:
	pass


## One physics tick of `delta` s in the state.
func tick(_brain: MonsterBrain, _delta: float) -> void:
	pass


## The state ends: the brain moves on to another, or the same one afresh.
func exit(_brain: MonsterBrain) -> void:
	pass


## Where the head looks in this state, canonical; INF for straight ahead.
func look_target(_brain: MonsterBrain) -> Vector3:
	return Vector3.INF


## Whether the head is the state's own this tick: the brain then leaves it
## alone (no hit's bearing turns it) and the state turns it, or holds it,
## itself.
func holds_head(_brain: MonsterBrain) -> bool:
	return false


## The player to hunt (Leads.quarry), of those it can get at; 0 for none.
func _quarry(brain: MonsterBrain) -> int:
	return Leads.quarry(brain.perception.memory, brain.position, _can_reach.bind(brain))


## Whether it could attack someone standing at `point` from ground it can
## walk, within its leash.
func _can_reach(point: Vector3, brain: MonsterBrain) -> bool:
	return brain.steering.can_reach(point, AttackReach.furthest(brain.archetype))


## What to look into (Leads.lead), seen after `since` on Perception's clock.
func _lead(brain: MonsterBrain, since: float) -> Percept:
	if brain.now() >= brain.shuns_until:
		return Leads.lead(brain.percepts, brain.perception.memory, since)
	var within: Array[Percept] = brain.percepts.filter(
		func(percept: Percept) -> bool: return not _is_off_map(
			brain, _further_out(brain, percept.position, brain.archetype.off_map_doubt))
	)
	return Leads.lead(within, brain.perception.memory, since)


## `point`, moved `by` m away from its home.
static func _further_out(brain: MonsterBrain, point: Vector3, by: float) -> Vector3:
	return point + (point - brain.home).normalized() * by


## Whether `point` is too far beyond the ground it can walk to be worth
## waiting for (MonsterArchetype.off_map_seconds); never for most kinds. What
## is near its den (run_home_beyond) and not on that ground is in a house or on
## its roof, not out there: it goes as near to that as it can.
func _is_off_map(brain: MonsterBrain, point: Vector3) -> bool:
	var archetype: MonsterArchetype = brain.archetype
	if archetype.off_map_seconds <= 0.0 or not _is_far_out(brain, point):
		return false
	return not brain.steering.can_reach(point, archetype.off_map_margin)


## Whether `point` is further from its den than run_home_beyond.
static func _is_far_out(brain: MonsterBrain, point: Vector3) -> bool:
	var off: Vector3 = point - brain.home
	return Vector2(off.x, off.z).length() > brain.archetype.run_home_beyond


## It has spotted `peer`: it howls first (HOWL) unless its pack has within
## howl_cooldown, else it hunts them at once (HUNT, aux the peer).
func _engage(brain: MonsterBrain, peer: int) -> void:
	brain.quarry = peer
	if brain.coordinator.may_howl(brain.now()):
		brain.go(MonsterStateId.Id.HOWL)
	else:
		brain.go(MonsterStateId.Id.HUNT, Vector3.ZERO, peer)


## It looks into `percept`: INVESTIGATE at its point, within the leash, with
## its Percept.Kind as the aux.
func _investigate(brain: MonsterBrain, percept: Percept) -> void:
	brain.digs_for = _digs_for(brain, percept)
	brain.go(MonsterStateId.Id.INVESTIGATE, _leashed(brain, percept.position), percept.kind)


## How long it would dig at what gave off `percept`, s; 0 for what it can
## leave alone.
func _digs_for(brain: MonsterBrain, percept: Percept) -> float:
	if brain.archetype.dig == null or percept.kind != Percept.Kind.LURE:
		return 0.0
	return brain.archetype.dig.seconds_after(percept.sound_id)


## `point`, or where the brain's leash (leash_radius round home) stops it.
func _leashed(brain: MonsterBrain, point: Vector3) -> Vector3:
	return Leads.leashed(point, brain.home, brain.archetype.leash_radius)


## After a howl, an attack or a stagger: it hunts its quarry again while its
## Perception still remembers them and last saw them up (HUNT sorts out the
## rest), else another player it has spotted; with none, it leaves the hunt
## and looks into the latest hit it remembers, or searches where it stands.
## One that has given up does none of that: it goes home (YIELD).
func _resume(brain: MonsterBrain) -> void:
	if brain.monster.has_given_up():
		brain.go(MonsterStateId.Id.YIELD)
		return
	var quarry: int = brain.quarry
	var memory: PlayerMemory = brain.perception.memory_of(quarry) if quarry != 0 else null
	if memory == null or memory.seen_condition != PlayerCondition.Kind.ALIVE:
		quarry = _quarry(brain)
	if quarry != 0:
		brain.go(MonsterStateId.Id.HUNT, Vector3.ZERO, quarry)
		return
	brain.coordinator.leave_engagement(brain.id)
	var hit: Percept = brain.perception.memory.latest(Percept.Kind.HIT)
	if hit != null:
		_investigate(brain, hit)
	else:
		brain.go(MonsterStateId.Id.SEARCH, _leashed(brain, brain.position))


## What a calm state heeds when it decides: a player it spotted (HOWL or
## HUNT), else something to look into seen after `since` (INVESTIGATE).
## Returns whether it moved on.
func _heed(brain: MonsterBrain, since: float) -> bool:
	if not brain.deciding:
		return false
	var spotted: int = _quarry(brain)
	if spotted != 0:
		_engage(brain, spotted)
		return true
	var lead: Percept = _lead(brain, since)
	if lead != null:
		_investigate(brain, lead)
		return true
	return false
