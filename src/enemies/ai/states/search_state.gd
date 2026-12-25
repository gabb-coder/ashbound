class_name SearchState
extends MonsterState
## SEARCH: for search_seconds it casts about where it last knew something to
## be (param, canonical): at search_speed to search_points points of the
## ground within search_radius of it (and its leash), one after another,
## then it stands and sniffs. When the time is up it goes back to ROAM,
## which heads home; one that runs home from so far off (run_home_beyond) does
## that first, as INVESTIGATE of its den. A sound, hit or new suspicion sends it to INVESTIGATE;
## a player it spots, to HOWL or HUNT.

var _points: Array[Vector3] = []
var _next: int = 0
## When it gives up, now().
var _until: float = -INF
## When it began, on Perception's clock.
var _since: float = -INF


func enter(brain: MonsterBrain) -> void:
	var settings: PerceptionSettings = brain.perception.settings
	var centre: Vector3 = brain.monster.state_param
	_points = []
	for index: int in settings.search_points:
		var point: Vector3 = brain.steering.random_ground_point(
			centre, settings.search_radius, brain.rng
		)
		if point.is_finite():
			_points.append(_leashed(brain, point))
	_next = 0
	_until = brain.now() + settings.search_seconds
	_since = brain.perception.now()


func tick(brain: MonsterBrain, delta: float) -> void:
	if _heed(brain, _since):
		return
	if brain.now() >= _until:
		_give_up(brain)
		return
	if _next >= _points.size():
		brain.steering.stand(delta)
		return
	var arrived: bool = brain.steering.move_to(_points[_next], brain.archetype.search_speed, delta)
	if arrived or not brain.steering.follower.has_way():
		_next += 1


## Judged by where it searched: one that has no way home, and searched there
## in its mind, does not set out for it again and again.
func _give_up(brain: MonsterBrain) -> void:
	var furthest: float = brain.archetype.run_home_beyond
	var off: Vector3 = brain.home - brain.monster.state_param
	if furthest > 0.0 and Vector2(off.x, off.z).length() > furthest:
		brain.digs_for = 0.0
		brain.go(MonsterStateId.Id.INVESTIGATE, brain.home, Percept.Kind.THREAT)
	else:
		brain.go(MonsterStateId.Id.ROAM)


## The points it goes to, in order, canonical.
func points() -> Array[Vector3]:
	return _points
