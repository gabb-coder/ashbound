class_name DigState
extends MonsterState
## DIG: something rang in a wall and it cannot leave it alone. It goes to its
## own place along the wall (aux DIG_GOING, param where it will stand), squares
## up to it, and digs there (aux DIG_DIGGING, param the foot of the wall in
## front of it), beside any packmates at theirs, until as long after it began
## or last heard it ring as that sound holds it (DigSettings.linger). Then it
## stops where it is and listens (aux DIG_LISTENING), its head up and turning
## from side to side, its ears keener than at any other time, and after
## listen_seconds of that goes home (ROAM).
##
## As it digs it hears nothing but tin. Every ring near there starts its time
## again, or sets it digging again; one further off calls it away
## (INVESTIGATE). So do a hit and a packmate's howl; a player it spots sends it
## to HOWL or HUNT. Listening, it heeds whatever a calm animal does. A place it
## cannot get to it leaves for SEARCH.

var _stand: Vector3 = Vector3.INF
## The wall before it: a point of it at its feet, and the way it faces.
var _wall: Vector3 = Vector3.INF
var _out: Vector3 = Vector3.ZERO
## Which of the three it is at (MonsterStateId.DIG_*).
var _doing: int = MonsterStateId.DIG_GOING
## How long it digs after what it heard last, s; and when it stops digging, or
## listening, and stops trying to get there, now().
var _lasts: float = 0.0
var _until: float = INF
var _there_by: float = INF
var _square_by: float = INF
## When it began to listen, on Perception's clock.
var _since: float = -INF


func enter(brain: MonsterBrain) -> void:
	var settings: DigSettings = brain.archetype.dig
	var param: Vector3 = brain.monster.state_param
	_doing = brain.monster.state_aux
	_lasts = brain.digs_for if brain.digs_for > 0.0 else settings.dig_seconds
	brain.digs_for = 0.0
	var is_there: bool = _doing != MonsterStateId.DIG_GOING
	_stand = brain.position if is_there else param
	_wall = param if is_there else Vector3.INF
	_until = brain.now() + _lasts
	_there_by = brain.now() + settings.going_seconds
	_square_by = INF
	if not is_there:
		var wall: DigPlaces.Wall = DigPlaces.wall_near(brain.steering, settings, _stand)
		if wall != null:
			_wall = Vector3(wall.at.x, _stand.y, wall.at.z)
			_out = wall.out


func exit(brain: MonsterBrain) -> void:
	brain.perception.ear.keenness = 1.0


func tick(brain: MonsterBrain, delta: float) -> void:
	if brain.deciding and _is_called_away(brain):
		return
	match _doing:
		MonsterStateId.DIG_GOING:
			if not _wall.is_finite() or brain.now() >= _there_by:
				brain.go(MonsterStateId.Id.SEARCH, _stand)
			else:
				_go(brain, delta)
		MonsterStateId.DIG_DIGGING:
			if brain.now() >= _until:
				_begin(brain, MonsterStateId.DIG_LISTENING, brain.archetype.dig.listen_seconds)
			brain.steering.drive(Vector3.ZERO, brain.steering.yaw_to(_wall), delta)
		MonsterStateId.DIG_LISTENING:
			if brain.now() >= _until:
				brain.go(MonsterStateId.Id.ROAM)
			else:
				brain.steering.drive(Vector3.ZERO, brain.steering.yaw_to(_wall), delta)


func look_target(brain: MonsterBrain) -> Vector3:
	if _doing != MonsterStateId.DIG_LISTENING:
		return _wall
	var t: float = brain.now() - brain.monster.state_started_at
	var turned: float = DigMotion.turned(brain.archetype.dig, t, brain.id % 2 == 1)
	return brain.position + (_wall - brain.position).rotated(Vector3.UP, turned)


## From here on, for `seconds`, it digs or listens at its place.
func _begin(brain: MonsterBrain, doing: int, seconds: float) -> void:
	_doing = doing
	_until = brain.now() + seconds
	_since = brain.perception.now()
	var is_listening: bool = doing == MonsterStateId.DIG_LISTENING
	brain.perception.ear.keenness = brain.archetype.dig.listen_hearing if is_listening else 1.0
	brain.restate(_wall, doing)


## It runs to a point a little further out than its place, steps to where it
## has its own stretch of wall straight ahead, and squares up to it. It cannot
## walk backwards, so it never runs right up to the wall.
func _go(brain: MonsterBrain, delta: float) -> void:
	var settings: DigSettings = brain.archetype.dig
	var short_of: Vector3 = _stand + _out * settings.run_up
	var off: Vector3 = short_of - brain.position
	off.y = 0.0
	if _square_by == INF:
		if off.length() > brain.archetype.arrive_distance:
			brain.steering.move_to(short_of, brain.archetype.threat_speed, delta)
			if not brain.steering.follower.has_way():
				_there_by = -INF
			return
		_square_by = brain.now() + settings.settle_seconds
	var clear: float = (brain.position - _wall).dot(_out) - settings.stand_off
	var aside: float = absf(off.dot(_out.cross(Vector3.UP)))
	if aside > settings.place_slack and clear > 0.0 and brain.now() < _square_by:
		var step: Vector3 = (off * 3.0).limit_length(settings.settle_speed)
		brain.steering.drive(step, MonsterMotor.yaw_of(off), delta)
		return
	var facing: float = MonsterMotor.yaw_of(-_out)
	var turned: float = absf(angle_difference(brain.monster.motor.facing, facing))
	if (absf(clear) < 0.05 and turned < 0.1) or brain.now() >= _square_by + settings.settle_seconds:
		_wall = brain.position - _out * (clear + settings.stand_off)
		_begin(brain, MonsterStateId.DIG_DIGGING, _lasts)
		return
	var closer: float = clampf(clear * 4.0, 0.0, settings.settle_speed) if turned < 0.5 else 0.0
	brain.steering.drive(-_out * closer, facing, delta)


## Whether something it heeds has taken it off its work.
func _is_called_away(brain: MonsterBrain) -> bool:
	for percept: Percept in brain.percepts:
		if percept.kind == Percept.Kind.LURE and _is_same_wall(brain, percept.position):
			_ring_again(brain, brain.archetype.dig.seconds_after(percept.sound_id))
	if _doing == MonsterStateId.DIG_LISTENING:
		return _heed(brain, _since)
	var spotted: int = _quarry(brain)
	if spotted != 0:
		_engage(brain, spotted)
		return true
	for percept: Percept in brain.percepts:
		var kind: Percept.Kind = percept.kind
		var is_elsewhere: bool = kind == Percept.Kind.LURE and not _is_same_wall(brain, percept.position)
		if is_elsewhere or kind == Percept.Kind.HIT or kind == Percept.Kind.CALL:
			_investigate(brain, percept)
			return true
	return false


## The wall it is at, or on its way to, rang: it keeps at it for `seconds`
## more, or for what is left of its time if that is longer.
func _ring_again(brain: MonsterBrain, seconds: float) -> void:
	match _doing:
		MonsterStateId.DIG_GOING:
			_lasts = maxf(_lasts, seconds)
		MonsterStateId.DIG_DIGGING:
			_until = maxf(_until, brain.now() + seconds)
		MonsterStateId.DIG_LISTENING:
			_begin(brain, MonsterStateId.DIG_DIGGING, seconds)


func _is_same_wall(brain: MonsterBrain, at: Vector3) -> bool:
	var off: Vector3 = at - _stand
	return Vector2(off.x, off.z).length() <= brain.archetype.dig.same_wall
