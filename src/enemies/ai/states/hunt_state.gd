class_name HuntState
extends MonsterState
## HUNT: it closes on the player it hunts (aux, the peer) as it remembers
## them: where it sees them now, else where it last saw them. While it has
## them spotted it is in its pack's hunt for them (join_engagement) and goes
## to the slot round them the coordinator gives it (worked out afresh at
## hunt_refresh_hz), laid out from its own view of them, put on the ground
## and, where a WORLD ray from their chest is blocked, pulled in to
## slot_cover_margin short of what blocks it (never inside min_slot_radius).
## With no slot free it holds off between slot_radius and stalk_radius. It
## runs outside stalk_radius and stalks inside, pushed off its packmates.
##
## Within token_max_distance of a quarry in sight it puts itself forward for
## an attack token on the ticks all the pack's hunters do (token_ask_hz, not
## spread), so the coordinator weighs them together, flankers first; holding
## one, it asks again each time it decides, so the token is taken back once
## the quarry is not open to attack, gives it back once the quarry is out of
## sight, and closes in (AttackReach.close_in_distance).
## Once an attack reaches them (AttackReach.pick), with them in sight and
## within attack_front_angle of its front, it asks the brain to begin it
## (begin_attack). Between its decisions (brain.deciding) and those ticks it
## keeps to the way it last chose; holding a token, it also begins the
## attack the moment one reaches.
##
## It gives up on a quarry out of sight for lost_sight_seconds (INVESTIGATE
## where they were last seen), one it no longer remembers (SEARCH there), one
## it last saw not up and one it has not been able to get at for
## out_of_reach_seconds: then it hunts another it has spotted, or searches.

## The slot it was last given (an index into slot_angles); -1 for none.
var slot: int = -1
var _peer: int = 0
var _last_known: Vector3 = Vector3.INF
## Where it heads, canonical, worked out at hunt_refresh_hz; INF for not yet;
## and how fast, m/s.
var _goal: Vector3 = Vector3.INF
var _speed: float = 0.0
## Whether it held an attack token last tick.
var _holding: bool = false
## Where it takes the quarry to be this tick, canonical, and its view of
## them for the coordinator (kept, not made afresh each tick).
var _quarry_at: Vector3 = Vector3.INF
## Since when it has not been able to get at them (now()); NAN while it can.
var _barred_since: float = NAN
var _view: Dictionary = {}
## Every how many ticks it works out its goal, and the pack's hunters put
## themselves forward for tokens.
var _refresh_ticks: int = 1
var _ask_ticks: int = 1


func enter(brain: MonsterBrain) -> void:
	_peer = brain.monster.state_aux
	brain.quarry = _peer
	var rate: float = Engine.physics_ticks_per_second
	_refresh_ticks = maxi(roundi(rate / brain.settings.hunt_refresh_hz), 1)
	_ask_ticks = maxi(roundi(rate / brain.settings.token_ask_hz), 1)
	_last_known = Vector3.INF
	_goal = Vector3.INF
	_holding = false
	_barred_since = NAN
	_quarry_at = Vector3.INF
	slot = -1


func exit(brain: MonsterBrain) -> void:
	# An attack it begins keeps its place in the hunt, and its token, which
	# the attack's own states give back (RECOVER, STAGGER, an abort).
	if brain.monster.state != MonsterStateId.Id.WINDUP:
		brain.coordinator.leave_engagement(brain.id)
	slot = -1


func tick(brain: MonsterBrain, delta: float) -> void:
	var asking: bool = Engine.get_physics_frames() % _ask_ticks == 0
	if not (brain.deciding or asking) and _goal.is_finite():
		if not (_holding and _attacks_now(brain)):
			brain.steering.keep_on(delta)
		return
	var memory: PlayerMemory = brain.perception.memory_of(_peer)
	var sensed_at: float = brain.perception.now()
	if memory == null:
		var around: Vector3 = _last_known
		brain.go(MonsterStateId.Id.SEARCH, _leashed(
			brain, around if around.is_finite() else brain.position
		))
		return
	_last_known = memory.seen_position
	if brain.deciding and (
		memory.seen_condition != PlayerCondition.Kind.ALIVE or _is_barred(brain)
	):
		var other: int = _quarry(brain)
		if other != 0 and other != _peer:
			brain.go(MonsterStateId.Id.HUNT, Vector3.ZERO, other)
		else:
			brain.go(MonsterStateId.Id.SEARCH, _leashed(brain, _last_known))
		return
	if brain.deciding and memory.has_lost_sight(sensed_at):
		var lost_at: Vector3 = _leashed(brain, _last_known)
		brain.go(MonsterStateId.Id.INVESTIGATE, lost_at, Percept.Kind.SIGHT)
		return
	_close(brain, memory, sensed_at, delta)


## Whether its quarry has been out of its reach for too long.
func _is_barred(brain: MonsterBrain) -> bool:
	# Asked no more often than it works out where to go.
	if (Engine.get_physics_frames() + brain.id) % _refresh_ticks != 0:
		return false
	if _can_reach(_last_known, brain):
		_barred_since = NAN
		return false
	if is_nan(_barred_since):
		_barred_since = brain.now()
	return brain.now() - _barred_since >= brain.settings.out_of_reach_seconds


func look_target(_brain: MonsterBrain) -> Vector3:
	return _quarry_at


func _close(brain: MonsterBrain, memory: PlayerMemory, sensed_at: float, delta: float) -> void:
	var archetype: MonsterArchetype = brain.archetype
	var id: int = brain.id
	if brain.deciding and memory.spotted:
		brain.coordinator.join_engagement(id, _peer)
	elif brain.deciding:
		brain.coordinator.leave_engagement(id)
	var quarry_at: Vector3 = memory.position_at(sensed_at)
	_quarry_at = quarry_at
	var to_quarry: Vector3 = quarry_at - brain.position
	var apart: float = Vector2(to_quarry.x, to_quarry.z).length()
	var frame: int = Engine.get_physics_frames()
	var holding: bool = brain.coordinator.token_peer(id) == _peer
	if holding and not memory.visible:
		# A token needs the quarry in sight: it goes back once they are not.
		brain.coordinator.release_token(id, brain.now())
		holding = false
	var asks: bool = memory.visible and apart <= archetype.token_max_distance
	asks = asks and (holding or frame % _ask_ticks == 0)
	var refresh: bool = not _goal.is_finite() or (frame + id) % _refresh_ticks == 0
	var view: Dictionary = _view
	if asks or refresh or _holding:
		view[PackCoordinator.POSITION] = quarry_at
		view[PackCoordinator.YAW] = memory.seen_yaw if memory.visible else NAN
		view[PackCoordinator.VELOCITY] = memory.seen_velocity
		view[PackCoordinator.TIME] = memory.seen_at
	var now: float = brain.now()
	if asks:
		holding = brain.coordinator.request_token(id, _peer, _info(view, memory), now)
	var lost: float = AttackReach.lost_to_hill(archetype, brain.monster.tilt)
	if holding:
		var attack: int = AttackReach.pick(archetype, apart + lost)
		var facing: float = brain.monster.motor.facing
		var ahead: bool = AttackReach.in_front(facing, to_quarry, brain.settings.attack_front_angle)
		if attack >= 0 and ahead and brain.begin_attack(attack, _peer):
			return
	if refresh or holding != _holding:
		slot = brain.coordinator.slot_index_for(id, _peer, view, now)
		if holding:
			_goal = _around(brain, quarry_at, AttackReach.close_in_distance(archetype) - lost)
		else:
			_goal = _slot_goal(brain, view, quarry_at, apart)
	_holding = holding
	_speed = archetype.run_speed if apart > archetype.stalk_radius else archetype.stalk_speed
	brain.steering.move_to(_goal, _speed, delta)


## Between decisions, holding a token: whether an attack on its quarry, up
## and in sight, reaches and they are in front; then it begins it.
func _attacks_now(brain: MonsterBrain) -> bool:
	var memory: PlayerMemory = brain.perception.memory_of(_peer)
	if memory == null or not memory.visible or brain.coordinator.token_peer(brain.id) != _peer:
		return false
	if memory.seen_condition != PlayerCondition.Kind.ALIVE:
		return false
	_quarry_at = memory.position_at(brain.perception.now())
	var to_quarry: Vector3 = _quarry_at - brain.position
	var apart: float = Vector2(to_quarry.x, to_quarry.z).length()
	apart += AttackReach.lost_to_hill(brain.archetype, brain.monster.tilt)
	var attack: int = AttackReach.pick(brain.archetype, apart)
	var front: float = brain.settings.attack_front_angle
	if attack < 0 or not AttackReach.in_front(brain.monster.motor.facing, to_quarry, front):
		return false
	return brain.begin_attack(attack, _peer)


## A token request's info: `view`, whether `memory` last saw the quarry up
## and protected, and in sight.
func _info(view: Dictionary, memory: PlayerMemory) -> Dictionary:
	var info: Dictionary = view.duplicate()
	info[PackCoordinator.ALIVE] = memory.seen_condition == PlayerCondition.Kind.ALIVE
	info[PackCoordinator.PROTECTED] = memory.seen_protected
	info[PackCoordinator.SIGHT] = true
	return info


## Its slot's point on the ground, pulled in where the quarry cannot see it;
## with no slot, a place to hold off at, `apart` m being how far it is now.
func _slot_goal(brain: MonsterBrain, view: Dictionary, quarry_at: Vector3, apart: float) -> Vector3:
	var archetype: MonsterArchetype = brain.archetype
	var id: int = brain.id
	var point: Vector3 = Vector3.INF
	if slot >= 0:
		point = brain.coordinator.slot_point_for(id, _peer, view)
	if not point.is_finite():
		return _around(brain, quarry_at, clampf(apart, archetype.slot_radius, archetype.stalk_radius))
	var rise: Vector3 = Vector3.UP * brain.perception.settings.chest_height_stand
	var blocked: Vector3 = brain.steering.first_blocked(quarry_at + rise, point + rise)
	if blocked.is_finite():
		var out: Vector3 = point - quarry_at
		out.y = 0.0
		var cover: Vector3 = blocked - quarry_at
		var reach: float = Vector2(cover.x, cover.z).length() - brain.settings.slot_cover_margin
		point = quarry_at + out.normalized() * maxf(reach, archetype.min_slot_radius)
	return brain.steering.ground_point(point)


## The point of the ground `distance` m from the quarry on its side of them.
func _around(brain: MonsterBrain, quarry_at: Vector3, distance: float) -> Vector3:
	var out: Vector3 = brain.position - quarry_at
	out.y = 0.0
	if out.is_zero_approx():
		out = -MonsterMotor.forward_of(brain.monster.motor.facing)
	return brain.steering.ground_point(quarry_at + out.normalized() * distance)
