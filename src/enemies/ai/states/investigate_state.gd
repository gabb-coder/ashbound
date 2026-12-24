class_name InvestigateState
extends MonsterState
## INVESTIGATE: it looks into a point (param, canonical, within its leash;
## aux the Percept.Kind that drew it). For notice_seconds it stands still,
## head towards the point; then it goes there, at threat_speed for a threat,
## a hit or a quarry it lost sight of, else at investigate_speed. A sound,
## hit or suspicion that comes meanwhile, of a kind at least as pressing,
## moves the point (within the leash) without starting over. Within
## reach_point_distance of the point, or at the end of its way there (or
## with no way there), it goes to SEARCH round it. A kind that
## digs goes from a sound it cannot leave alone (LURE) to DIG instead, once it
## is near and there is a place at a wall there for it. A player it spots sends
## it to HOWL or HUNT.

var _point: Vector3 = Vector3.INF
var _kind: int = Percept.Kind.NONE
## When it stops noticing and moves, now().
var _moves_at: float = INF
## The last tick's Perception clock: suspicions newer than this move it.
var _since: float = -INF


func enter(brain: MonsterBrain) -> void:
	_point = brain.monster.state_param
	_kind = brain.monster.state_aux
	_moves_at = brain.now() + brain.archetype.notice_seconds
	_since = brain.perception.now()


func tick(brain: MonsterBrain, delta: float) -> void:
	if brain.deciding:
		var quarry: int = _quarry(brain)
		if quarry != 0:
			_engage(brain, quarry)
			return
		var lead: Percept = _lead(brain, _since)
		_since = brain.perception.now()
		if lead != null and lead.kind >= _kind:
			_point = _leashed(brain, lead.position)
			_kind = lead.kind
			brain.digs_for = maxf(brain.digs_for, _digs_for(brain, lead))
	if brain.now() < _moves_at:
		return
	var off: Vector3 = _point - brain.position
	var reached: bool = Vector2(off.x, off.z).length() <= brain.settings.reach_point_distance
	if _picks_place(brain, off, reached):
		return
	if not reached:
		reached = brain.steering.move_to(_point, _speed(brain.archetype), delta)
		reached = reached or not brain.steering.follower.has_way()
	if reached:
		brain.go(MonsterStateId.Id.SEARCH, _point)


func look_target(_brain: MonsterBrain) -> Vector3:
	return _point


## Off to its own place at the wall that rang, if there is one.
func _picks_place(brain: MonsterBrain, off: Vector3, reached: bool) -> bool:
	var dig: DigSettings = brain.archetype.dig
	if dig == null or _kind != Percept.Kind.LURE or not (brain.deciding or reached):
		return false
	if not reached and Vector2(off.x, off.z).length() > dig.pick_within:
		return false
	var place: Vector3 = DigPlaces.pick(brain, _point)
	if place.is_finite():
		brain.go(MonsterStateId.Id.DIG, place, MonsterStateId.DIG_GOING)
	return place.is_finite()


func _speed(archetype: MonsterArchetype) -> float:
	var hurried: bool = _kind >= Percept.Kind.HIT
	return archetype.threat_speed if hurried else archetype.investigate_speed
