class_name DigState
extends MonsterState
## DIG: something rang in a wall and it cannot leave it alone. It goes to its
## own place along the wall (aux DIG_GOING, param where it will stand), squares
## up to it, and digs there (aux DIG_DIGGING, param the foot of the wall in
## front of it), beside any packmates at theirs, until dig_seconds after it
## began or last heard it ring; then it goes home (ROAM). Every ring near there starts
## that time again, and one further off calls it away (INVESTIGATE). So do a
## hit and a packmate's howl; a player it spots sends it to HOWL or HUNT.
## Shots and footfalls elsewhere do not. A place it cannot get to it leaves
## for SEARCH.

var _stand: Vector3 = Vector3.INF
## The wall before it: a point of it at its feet, and the way it faces.
var _wall: Vector3 = Vector3.INF
var _out: Vector3 = Vector3.ZERO
var _digging: bool = false
## When it stops digging, and stops trying to get there, now().
var _until: float = INF
var _there_by: float = INF
var _square_by: float = INF


func enter(brain: MonsterBrain) -> void:
	var settings: DigSettings = brain.archetype.dig
	var param: Vector3 = brain.monster.state_param
	_digging = brain.monster.state_aux == MonsterStateId.DIG_DIGGING
	_stand = brain.position if _digging else param
	_wall = param if _digging else Vector3.INF
	_until = brain.now() + settings.dig_seconds
	_there_by = brain.now() + settings.going_seconds
	_square_by = INF
	if not _digging:
		var wall: DigPlaces.Wall = DigPlaces.wall_near(brain.steering, settings, _stand)
		if wall != null:
			_wall = Vector3(wall.at.x, _stand.y, wall.at.z)
			_out = wall.out


func tick(brain: MonsterBrain, delta: float) -> void:
	if brain.deciding and _is_called_away(brain):
		return
	if brain.now() >= _until:
		brain.go(MonsterStateId.Id.ROAM)
	elif _digging:
		brain.steering.drive(Vector3.ZERO, brain.steering.yaw_to(_wall), delta)
	elif not _wall.is_finite() or brain.now() >= _there_by:
		brain.go(MonsterStateId.Id.SEARCH, _stand)
	else:
		_go(brain, delta)


func look_target(_brain: MonsterBrain) -> Vector3:
	return _wall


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
		_digging = true
		_until = brain.now() + settings.dig_seconds
		_wall = brain.position - _out * (clear + settings.stand_off)
		brain.restate(_wall, MonsterStateId.DIG_DIGGING)
		return
	var closer: float = clampf(clear * 4.0, 0.0, settings.settle_speed) if turned < 0.5 else 0.0
	brain.steering.drive(-_out * closer, facing, delta)


## Whether something it heeds has taken it off its work.
func _is_called_away(brain: MonsterBrain) -> bool:
	var spotted: int = _quarry(brain)
	if spotted != 0:
		_engage(brain, spotted)
		return true
	for percept: Percept in brain.percepts:
		match percept.kind:
			Percept.Kind.LURE:
				var off: Vector3 = percept.position - _stand
				if Vector2(off.x, off.z).length() > brain.archetype.dig.same_wall:
					_investigate(brain, percept)
					return true
				_until = brain.now() + brain.archetype.dig.dig_seconds
			Percept.Kind.HIT, Percept.Kind.CALL:
				_investigate(brain, percept)
				return true
	return false
