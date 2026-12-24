class_name Monster
extends CharacterBody3D
## One monster: its body, its hitboxes and its state. It does not think: on
## the host its brain decides each tick, in `thinking`, and acts through
## drive(), travel() and set_state().
##
## On the host (offline too) it moves through MonsterMotor and
## move_and_slide, poses its hitboxes after it moves and tells every peer
## each state it enters (EnemySync). On a client it is a replica
## (`is_replica`): ReplicatedMotion places it from the host's canonical
## snapshots at the client's view time, and in that tick it enters the
## states started by then (MonsterStateQueue) and poses its hitboxes there.
## Only MonsterPose poses hitboxes, so a round the host rewinds meets the
## body its shooter saw. A replica is hidden, and nothing can strike it,
## until it is first drawn. Dead, it stops colliding on every peer and meets
## only the world, so the living cannot shove it; the host's lies, sinks
## (MonsterCorpse) and is despawned.

## Host: once each physics tick, before it moves. Its brain decides here and
## moves it with drive() or travel(); left unmoved it brakes to a stand.
signal thinking(delta: float)
## It entered `state` (a MonsterStateId.Id) that started at `started_at`, the
## host moment on the session clock, s, with that state's `param` and `aux`.
## On the host as it is made and when set_state() is called; on a replica
## once its view reaches the start, `late_by` s after it (0 when on time).
signal state_entered(state: int, started_at: float, param: Vector3, aux: int, late_by: float)
## It has given up (has_given_up): on the host the moment it does, on a
## replica as it is first shown walking home.
signal gave_up

## What kind of monster this is: health, movement, poses, timings.
@export var archetype: MonsterArchetype = preload("res://src/enemies/archetypes/ashmaw.tres")

## A client's copy of the host's monster. Set before it enters the tree.
var is_replica: bool = false
## The kind EnemySync spawned it as, and the den it belongs to (-1: none).
var kind: StringName = &""
var den_index: int = -1
## Which of the story's animals it is (FetcherRoster), the same on every
## peer; 0 for a monster that is nobody in particular. Set as kind is.
var roster_number: int = 0
## The EnemySync that spawned it; left null, Combat's is used.
var sync: EnemySync
## Where the head looks from straight ahead, radians, positive to the left.
## The host's brain sets it; a replica draws what the host last sent.
var head_yaw: float = 0.0
## Turns what the brain wants into how the body moves. Host only.
var motor: MonsterMotor
## The state it is in, when that started (host moment, session s), and its
## param and aux (see MonsterStateId).
var state: int = MonsterStateId.Id.ROAM
var state_started_at: float = 0.0
var state_param: Vector3 = Vector3.ZERO
var state_aux: int = 0
## The host moment its hitboxes were last posed at, session s.
var pose_time: float = NAN
## How the ground it stands on tilts its body, in the root's own space: its
## hitboxes, collision, jaws and eyes go by it. The root stays upright.
var tilt: Basis = Basis.IDENTITY

var _given_up: bool = false
var _slope: MonsterSlope
var _queue: MonsterStateQueue = MonsterStateQueue.new()
var _moved_in_frame: int = -1
var _corpse: MonsterCorpse = MonsterCorpse.new(self)
## A replica: where it was last drawn, canonical; INF until it is.
var _drawn_at: Vector3 = Vector3.INF

@onready var damageable: Damageable = $Damageable
@onready var motion: ReplicatedMotion = $Motion
@onready var hitboxes: MonsterHitboxes = $Hitboxes
@onready var leg: MonsterLeg = $LegRay


## Before it enters the tree: its network id `id` (the same on every peer),
## kind, den, role, and the EnemySync spawning it, whose motion stream and
## tick stamps it then uses.
func prepare(id: int, spawned_as: StringName, den: int, replica: bool, by: EnemySync) -> void:
	(get_node(^"Damageable") as Damageable).target_id = id
	kind = spawned_as
	den_index = den
	is_replica = replica
	sync = by
	var replicated: ReplicatedMotion = get_node(^"Motion")
	replicated.stream = by.motion
	replicated.lag_compensation = by.lag_compensation


func _enter_tree() -> void:
	if is_node_ready():
		return
	# Before the Damageable is ready, so it starts at the archetype's health.
	var health: Damageable = get_node(^"Damageable")
	health.max_health = archetype.max_health
	health.display_name = archetype.display_name
	visible = not is_replica


func _ready() -> void:
	# Sent with each snapshot: the head's yaw from the body's.
	motion.aux_source = func() -> float: return head_yaw
	motor = MonsterMotor.new(archetype, global_rotation.y)
	_slope = MonsterSlope.new(archetype.pose, [hitboxes, $BodyShape])
	damageable.died.connect(_on_died)
	damageable.caught_up.connect(_update_collision)
	visibility_changed.connect(_update_collision)
	motion.posed.connect(_on_posed)
	EventBus.world_origin_shifted.connect(_on_world_origin_shifted)
	_update_collision()
	if not is_replica:
		_enter(MonsterStateId.Id.ROAM, _pose_stamp(), Vector3.ZERO, 0, 0.0)
		pose_hitboxes(_pose_stamp())


func _physics_process(delta: float) -> void:
	if is_replica or not multiplayer.is_server():
		return
	if state == MonsterStateId.Id.DEAD:
		var sunk: bool = _corpse.lie(_pose_stamp() - state_started_at, delta)
		if sunk and not is_queued_for_deletion():
			_sync().despawn(self)
	else:
		thinking.emit(delta)
		if _moved_in_frame != Engine.get_physics_frames():
			drive(Vector3.ZERO, motor.facing, delta)
	pose_hitboxes(_pose_stamp())


## Its network id, the same on every peer; set by prepare().
func get_target_id() -> int:
	return (get_node(^"Damageable") as Damageable).target_id


## The root's canonical position.
func get_world_position() -> Vector3:
	return WorldOrigin.to_world(global_position)


## Whether it has had enough: walking home or lying there (YIELD), or knocked
## about on the way. Any other state it enters, or getting up (YIELD_RISING),
## means it has been roused.
func has_given_up() -> bool:
	return _given_up


## Host: it has had enough, and will go home once it is over the stagger its
## brain puts it in, or up from the ground if it was getting up.
## set_state(YIELD) alone sends it home at once.
func give_up() -> void:
	if not _given_up:
		_given_up = true
		gave_up.emit()


## Host: moves it for one physics tick of `delta` s towards
## `desired_velocity` (m/s, only x and z are read) while it turns towards
## `desired_facing` (yaw, radians), accelerating, braking and turning at the
## archetype's rates (MonsterMotor), falling under its gravity and stepping
## up on its leg. `turn_rate_cap` (degrees per second) slows the turn, as
## RECOVER's skid does. Once a tick, from `thinking`.
func drive(
	desired_velocity: Vector3, desired_facing: float, delta: float, turn_rate_cap: float = INF
) -> void:
	if not is_replica:
		_move(motor.step(velocity, desired_velocity, desired_facing, delta, turn_rate_cap), delta)


## Host: moves it for one tick at exactly `ground_velocity` (m/s, x and z),
## facing as it does: only for authored moves from rest to rest that the
## motor's rates would blunt, the strike's lunge (MonsterMotor's
## lunge_step_speed) and the heavy stagger's slide. Once a tick.
func travel(ground_velocity: Vector3, delta: float) -> void:
	if not is_replica:
		_move(Vector3(ground_velocity.x, 0.0, ground_velocity.z), delta)


## Host: enters `new_state` (a MonsterStateId.Id) with its `param` and
## `aux`, and tells every peer. It starts at the next tick's stamp, when what
## is posed now is first seen (LagCompensation.pose_stamp). Corpses stay.
func set_state(new_state: int, param: Vector3 = Vector3.ZERO, aux: int = 0) -> void:
	if is_replica or state == MonsterStateId.Id.DEAD:
		return
	var started_at: float = _pose_stamp()
	_enter(new_state, started_at, param, aux, 0.0)
	_sync().broadcast_state(self, new_state, started_at, param, aux)


## Replica: the host entered `new_state` at `started_at` (session s) with
## `param` and `aux`. It is entered here once the view reaches that moment.
func queue_state(new_state: int, started_at: float, param: Vector3, aux: int) -> void:
	if is_replica:
		_queue.push(new_state, started_at, param, aux)


## Places the hitboxes where MonsterPose has them `at_time` (a host moment,
## session s) into the current state. A corpse's are off and stay put.
func pose_hitboxes(at_time: float) -> void:
	pose_time = at_time
	if state == MonsterStateId.Id.DEAD:
		return
	var state_time: float = at_time - state_started_at
	hitboxes.pose(archetype, state, state_time, state_aux, state_param, head_yaw)
	tilt = _slope.lay(get_world_position(), global_rotation.y)


func _enter(new_state: int, started_at: float, param: Vector3, aux: int, late_by: float) -> void:
	state = new_state
	state_started_at = started_at
	state_param = param
	state_aux = aux
	_update_collision()
	if new_state == MonsterStateId.Id.YIELD and aux != MonsterStateId.YIELD_RISING:
		give_up()
	elif new_state != MonsterStateId.Id.STAGGER and new_state != MonsterStateId.Id.DEAD:
		_given_up = false
	state_entered.emit(new_state, started_at, param, aux, maxf(late_by, 0.0))


func _move(ground: Vector3, delta: float) -> void:
	var fall: float = 0.0 if leg.standing else velocity.y - archetype.gravity * delta
	velocity = Vector3(ground.x, fall, ground.z)
	leg.carry(self, tilt != Basis.IDENTITY)
	global_rotation = Vector3(0.0, motor.facing, 0.0)
	_moved_in_frame = Engine.get_physics_frames()


## A replica drawn at `view_time`: it enters the states due by then, takes
## the head yaw that came with the snapshot, and poses its hitboxes there.
func _on_posed(view_time: float) -> void:
	if not is_replica:
		return
	for entry: MonsterStateQueue.Entry in _queue.take_due(view_time):
		_enter(entry.state, entry.started_at, entry.param, entry.aux, view_time - entry.started_at)
	head_yaw = motion.get_aux()
	_drawn_at = get_world_position()
	pose_hitboxes(view_time)


func _on_died() -> void:
	if not is_replica:
		set_state(MonsterStateId.Id.DEAD)
	_update_collision()


## The body blocks others and its hitboxes take rounds only while it is
## alive (DEAD on the host's word counts as dead) and, on a replica, drawn.
func _update_collision() -> void:
	var living: bool = damageable.is_alive() and state != MonsterStateId.Id.DEAD
	var solid: bool = living and (visible or not is_replica)
	collision_layer = PhysicsLayers.ENEMY_BODY if solid else 0
	if not living:
		collision_mask &= ~PhysicsLayers.ENEMY_BODY
	hitboxes.set_enabled(solid)


## Kept where it was drawn, in canonical space, when the local origin moves;
## a container's OriginShiftFollower, connected first, has it there already.
func _on_world_origin_shifted(_shift: Vector3) -> void:
	if is_replica and _drawn_at.is_finite():
		global_position = WorldOrigin.to_local(_drawn_at)


func _pose_stamp() -> float:
	return motion.lag_compensation.pose_stamp()


func _sync() -> EnemySync:
	return sync if sync != null else Combat.enemies
