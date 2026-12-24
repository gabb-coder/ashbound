class_name MonsterSteering
extends RefCounted
## How a monster's brain moves its body and turns its head, on the host, and
## what it asks of the baked ground and the world. The body only ever moves
## through Monster.drive(): towards the next corner of its way (PathFollower)
## (round any packmate standing there, PackCoordinator.way_round) plus the
## push off its packmates (separation, taken to act for separation_seconds),
## facing where it goes, or once nearly still what it looks at. The attack's
## states move it themselves, through drive() and travel() here
## (Monster.travel for the lunge and the slide). The head
## turns by 1 − exp(−head_turn_rate × Δt) of the way to what it looks at
## each tick, within max_head_yaw: for hit_look_seconds where a hit came
## from, else what its state looks at. Every goal is held within its leash:
## never further than leash_radius from home. Points are canonical.

## Its way over the ground.
var follower: PathFollower
## Its den, canonical, that its leash is tied to; INF for no leash.
var home: Vector3 = Vector3.INF
## Where the monster stood as this tick began, canonical, and the tick's
## pose stamp (MonsterBrain.now()): its brain sets both.
var at: Vector3 = Vector3.INF
var now: float = 0.0
## Whether it works out its move afresh this tick (its brain decides now).
## Otherwise a move like the last one, to a goal within corner_advance of
## its goal (or standing again), keeps the velocity and facing that chose.
var fresh: bool = true

var _monster: Monster
var _id: int = 0
var _settings: BrainSettings
var _coordinator: PackCoordinator
var _baker: NavBaker
## Returns what its state looks at, canonical (INF for straight ahead).
var _state_look: Callable
## Where a hit asked the head to look, canonical, and until when (pose
## stamp, s).
var _hit_look: Vector3 = Vector3.INF
var _hit_look_until: float = -INF
## What it looks at, worked out once a physics frame.
var _look: Vector3 = Vector3.INF
var _look_frame: int = -1
## The last move: its goal (INF for standing), the velocity and facing it
## chose (NAN before any) and whether it had arrived.
var _last_goal: Vector3 = Vector3.INF
var _last_desired: Vector3 = Vector3.ZERO
var _last_facing: float = NAN
var _last_arrived: bool = false
## How far the head may turn, radians, and the share of the way it turns in
## a tick of _share_delta s.
var _limit: float = 0.0
var _share: float = 0.0
var _share_delta: float = NAN


func _init(
	monster: Monster, settings: BrainSettings, coordinator: PackCoordinator, baker: NavBaker,
	state_look: Callable,
) -> void:
	_monster = monster
	_id = monster.get_target_id()
	at = monster.get_world_position()
	_settings = settings
	_coordinator = coordinator
	_baker = baker
	_state_look = state_look
	var archetype: MonsterArchetype = monster.archetype
	_limit = deg_to_rad(archetype.max_head_yaw)
	var ticks: int = maxi(roundi(archetype.repath_interval * Engine.physics_ticks_per_second), 1)
	var phase: float = float(posmod(_id, ticks)) / ticks
	follower = PathFollower.new(archetype, baker.find_path, phase)


## Heads for `goal`, within its leash, at up to `speed` m/s for this tick of
## `delta` s. Returns whether it has arrived at the end of the way; with no
## way there it stands and returns false.
func move_to(goal: Vector3, speed: float, delta: float) -> bool:
	if home.is_finite() and goal.is_finite():
		goal = Leads.leashed(goal, home, _monster.archetype.leash_radius)
	if _keeps(goal):
		_redrive(delta)
		return _last_arrived
	follower.aim(goal, at, now)
	_drive(follower.velocity(at, speed), delta, goal)
	_last_arrived = follower.arrived(at)
	return _last_arrived


## A tick between decisions that keeps to the last move (move_to's or
## stand's): its velocity and facing as they were chosen then.
func keep_on(delta: float) -> void:
	if is_nan(_last_facing):
		stand(delta)
	else:
		_redrive(delta)


## Stays where it is this tick, but for the push off packmates.
func stand(delta: float) -> void:
	if _keeps(Vector3.INF):
		_redrive(delta)
	else:
		_drive(Vector3.ZERO, delta, Vector3.INF)
		_last_arrived = false


## Turns the head for this tick of `delta` s towards what it looks at, or
## back to straight ahead.
func turn_head(delta: float) -> void:
	turn_head_to(look_target(), delta)


## Turns the head for this tick of `delta` s towards `look` (canonical; INF
## for straight ahead), whatever else it would look at: a state whose head
## is its own (MonsterState.holds_head) calls this itself.
func turn_head_to(look: Vector3, delta: float) -> void:
	var wanted: float = 0.0
	if look.is_finite():
		wanted = clampf(angle_difference(_monster.motor.facing, yaw_to(look)), -_limit, _limit)
	if delta != _share_delta:
		_share_delta = delta
		_share = 1.0 - exp(-_settings.head_turn_rate * delta)
	_monster.head_yaw = lerpf(_monster.head_yaw, wanted, _share)


## What it looks at now, canonical: where a hit came from until
## look_after_hit's time is up, else what its state looks at; INF for
## straight ahead. Worked out once a physics frame (look_again forgets it).
func look_target() -> Vector3:
	var frame: int = Engine.get_physics_frames()
	if frame == _look_frame:
		return _look
	_look_frame = frame
	_look = _hit_look if now < _hit_look_until else _state_look.call()
	return _look


## A hit asked the head to turn to `point` (canonical; INF for no hit) until
## `until` (pose stamp, s).
func look_after_hit(point: Vector3, until: float) -> void:
	if point.is_finite():
		_hit_look = point
		_hit_look_until = until
		_look_frame = -1


## Works out again what it looks at: its state changed.
func look_again() -> void:
	_look_frame = -1


## Moves the body for this tick of `delta` s through Monster.drive, as the
## attack's states do themselves: towards `velocity` (m/s) facing `facing`
## (yaw), turning no faster than `turn_rate_cap` (degrees per second). Its
## time counts as the body's (MonsterBrain.body_usec), not the brain's.
func drive(velocity: Vector3, facing: float, delta: float, turn_rate_cap: float = INF) -> void:
	var started: int = Time.get_ticks_usec()
	_monster.drive(velocity, facing, delta, turn_rate_cap)
	MonsterBrain.body_usec += Time.get_ticks_usec() - started


## Moves the body for this tick at exactly `velocity` (m/s, across the
## ground) through Monster.travel: the strike's lunge and the heavy
## stagger's slide. Timed as the body's, as drive() is.
func travel(velocity: Vector3, delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	_monster.travel(velocity, delta)
	MonsterBrain.body_usec += Time.get_ticks_usec() - started


## The yaw from where the monster stood this tick to `point`; its own facing
## when on it.
func yaw_to(point: Vector3) -> float:
	var out: Vector3 = point - at
	if Vector2(out.x, out.z).is_zero_approx():
		return _monster.motor.facing
	return MonsterMotor.yaw_of(out)


## The baked ground's nearest point to `point`, or INF.
func ground_point(point: Vector3) -> Vector3:
	return _baker.closest_point(point)


## Its way to `goal`, corner by corner; empty for none.
func find_way(goal: Vector3) -> PackedVector3Array:
	return _baker.find_path(_monster.get_world_position(), goal)


## Whether `point` is within `margin` m, across the ground, of ground it can
## walk inside its leash. With no ground baked it cannot tell: true.
func can_reach(point: Vector3, margin: float) -> bool:
	var held: Vector3 = point
	if home.is_finite():
		held = Leads.leashed(point, home, _monster.archetype.leash_radius)
	var ground: Vector3 = ground_point(held)
	if not ground.is_finite():
		return true
	return Vector2(ground.x - point.x, ground.z - point.z).length() <= margin


## A point of the baked ground within `radius` m of `centre` across the
## ground, drawn by `rng`; INF when search_point_tries tries found none.
func random_ground_point(centre: Vector3, radius: float, rng: RandomNumberGenerator) -> Vector3:
	for attempt: int in _settings.search_point_tries:
		var bearing: float = rng.randf() * TAU
		var out: Vector3 = Vector3(sin(bearing), 0.0, cos(bearing)) * sqrt(rng.randf()) * radius
		var point: Vector3 = ground_point(centre + out)
		var across: Vector3 = point - centre
		if point.is_finite() and Vector2(across.x, across.z).length() <= radius:
			return point
	return Vector3.INF


## Where a WORLD ray from `from` to `to` first meets the world; INF when
## nothing is in the way.
func first_blocked(from: Vector3, to: Vector3) -> Vector3:
	var hit: Dictionary = first_hit(from, to)
	return WorldOrigin.to_world(hit.position) if not hit.is_empty() else Vector3.INF


## What that ray meets, in local space; empty for nothing.
func first_hit(from: Vector3, to: Vector3) -> Dictionary:
	return WorldRay.cast(
		_monster.get_world_3d().direct_space_state,
		WorldOrigin.to_local(from), WorldOrigin.to_local(to)
	)


## Whether this tick's move, to `goal` (INF for standing), keeps to the last.
func _keeps(goal: Vector3) -> bool:
	if fresh or is_nan(_last_facing):
		return false
	if not goal.is_finite() or not _last_goal.is_finite():
		return not goal.is_finite() and not _last_goal.is_finite()
	return goal.distance_to(_last_goal) <= _monster.archetype.corner_advance


func _redrive(delta: float) -> void:
	drive(_last_desired, _last_facing, delta)


func _drive(wish: Vector3, delta: float, goal: Vector3) -> void:
	var push: Vector3 = _coordinator.separation(_id)
	var desired: Vector3 = _coordinator.way_round(_id, wish) + push * _settings.separation_seconds
	var facing: float = _monster.motor.facing
	var look: Vector3 = look_target()
	if Vector2(desired.x, desired.z).length() > _settings.face_travel_speed:
		facing = MonsterMotor.yaw_of(desired)
	elif look.is_finite():
		facing = yaw_to(look)
	_last_goal = goal
	_last_desired = desired
	_last_facing = facing
	_redrive(delta)
