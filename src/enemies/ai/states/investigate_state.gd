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
## it to HOWL or HUNT. A kind that keeps to the ground it can walk
## (off_map_seconds) does not go after what is beyond that: it only looks
## that way for so long, wherever it is, and runs home, and until it is there
## no shot or hit turns it round.

var _point: Vector3 = Vector3.INF
var _kind: int = Percept.Kind.NONE
## When it stops noticing and moves, now().
var _moves_at: float = INF
## The last tick's Perception clock: suspicions newer than this move it.
var _since: float = -INF
## Whether the point is beyond the ground it can walk; since when it stands
## and looks that way, now(), INF before that; and whether it has had enough
## of that and runs home.
var _is_beyond: bool = false
var _looks_since: float = INF
var _goes_home: bool = false


func enter(brain: MonsterBrain) -> void:
	_aim(brain, brain.monster.state_param, brain.monster.state_aux)
	_moves_at = brain.now() + brain.archetype.notice_seconds
	_since = brain.perception.now()
	_looks_since = INF
	_goes_home = false


func tick(brain: MonsterBrain, delta: float) -> void:
	if brain.deciding:
		var quarry: int = _quarry(brain)
		if quarry != 0:
			_engage(brain, quarry)
			return
		var lead: Percept = _lead(brain, _since)
		_since = brain.perception.now()
		if lead != null and lead.kind >= _kind and not _keeps_going_home(lead):
			_aim(brain, _leashed(brain, lead.position), lead.kind)
			brain.digs_for = maxf(brain.digs_for, _digs_for(brain, lead))
	if brain.now() < _moves_at:
		return
	var off: Vector3 = _point - brain.position
	var reached: bool = _off(brain.position, _point) <= brain.settings.reach_point_distance
	if _picks_place(brain, off, reached):
		return
	if _is_beyond:
		_look_that_way(brain, delta)
		return
	if not reached:
		reached = brain.steering.move_to(_point, _speed(brain.archetype), delta)
		reached = reached or not brain.steering.follower.has_way()
	if reached:
		brain.go(MonsterStateId.Id.SEARCH, _point)


func look_target(_brain: MonsterBrain) -> Vector3:
	return _point


func _aim(brain: MonsterBrain, point: Vector3, kind: int) -> void:
	_point = point
	_kind = kind
	# From far off it may have heard it further out than it was: only what is
	# out there all the same is given up.
	var misheard: float = brain.archetype.perception.localization_error_fraction * _off(brain.position, point)
	_is_beyond = _is_off_map(brain, _further_out(brain, point, -misheard), kind)


static func _off(from: Vector3, to: Vector3) -> float:
	return Vector2(to.x - from.x, to.z - from.z).length()


## It cannot get at what it hears out there, and to go and stand at the edge
## would only show it to whoever shoots from there.
func _look_that_way(brain: MonsterBrain, delta: float) -> void:
	_looks_since = minf(_looks_since, brain.now())
	if brain.now() < _looks_since + brain.archetype.off_map_seconds:
		brain.steering.stand(delta)
		return
	brain.shuns_until = brain.now() + brain.archetype.off_map_shuns
	_looks_since = INF
	_goes_home = true
	_aim(brain, brain.home, Percept.Kind.THREAT)
	brain.restate(_point, _kind)


func _keeps_going_home(lead: Percept) -> bool:
	return _goes_home and lead.kind in [Percept.Kind.THREAT, Percept.Kind.HIT]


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
