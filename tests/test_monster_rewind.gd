extends EnemySyncCase
## A client's hit claim on a running monster's throat, across a real ENet
## connection. The host runs its monster; the client draws its copy from the
## host's snapshots, posed at the client's view time, and claims a round
## aimed at the copy's throat as drawn. The host judges it by rewinding the
## monster to where the client saw it, and the throat's ×2.5 reaches both
## peers' Damageables; judged where the monster has run on to, the same claim
## would be refused; the host's hit carries when the round met the pose it
## was judged on. A round through the drawn head claimed as a throat hit is
## refused, and so is a claim on a corpse.
##
## Both peers share this process's Combat and physics world. So the copy's
## Damageable is let into Combat's register just while it enters and the
## host's is put back at once (the host's is the one judged); the stand-in
## Combat applies the host's damage results to the copy; and the host's
## monster does not collide with its own copy.

const REWIND_PORT: int = 47804
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
const THROAT: StringName = &"throat"
## Where the monster starts, canonical, and the way it runs. The client
## stands this far from its run, square to it, when it fires.
const RUN_FROM: Vector3 = Vector3(-30.0, 0.0, -12.0)
const RUN_TOWARD: Vector3 = Vector3.RIGHT
const SHOOTER_DISTANCE: float = 12.0
const FLOOR_SIZE: Vector3 = Vector3(200.0, 1.0, 60.0)
const EYE_HEIGHT: float = 1.6
## How fast it must be running before the client fires: most of its full
## run, so its copy trails it by more than a throat's reach, share.
const RUNNING: float = 0.9
## Long enough for the clock, the view delay, a pose-age report and a full
## run, ticks.
const SETTLE_TICKS: int = 240
## A claim reaches the host this long after its round was fired, as over a
## slow link one way, s.
const CLAIM_LATENCY: float = 0.15
const KILLING_BLOW: float = 1000.0

var _monster: Monster
var _copy: Monster


func _port() -> int:
	return REWIND_PORT


func before_each() -> void:
	await super()
	var ground: StaticBody3D = StaticBody3D.new()
	ground.collision_layer = PhysicsLayers.WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = FLOOR_SIZE
	ground.add_child(shape)
	ground.position = Vector3(0.0, -FLOOR_SIZE.y * 0.5, RUN_FROM.z)
	add_child_autofree(ground)
	watch_signals(Combat)
	_monster = Combat.enemies.spawn(ASHMAW, DEN, RUN_FROM, MonsterMotor.yaw_of(RUN_TOWARD))
	_monster.collision_mask = PhysicsLayers.WORLD
	_monster.thinking.connect(_run)
	var id: int = _monster.get_target_id()
	assert_true(await _until(func() -> bool: return _client_sync._held.has(id)), "sent")
	Combat.unregister_target(_monster.damageable)
	_register_client_packs()
	_copy = _client_sync.get_monster(id)
	Combat.unregister_target(_copy.damageable)
	Combat.register_target(_monster.damageable)
	_client_combat.targets[id] = _copy.damageable
	_sync_client_clock()
	var settled: Callable = func() -> bool:
		var reported: bool = Combat.lag_compensation._report_times.has(_client_id())
		var speed: float = Vector2(_monster.velocity.x, _monster.velocity.z).length()
		return reported and _copy.visible and speed >= _monster.archetype.run_speed * RUNNING
	assert_true(await _until(settled, SETTLE_TICKS), "drawn, reported and running")


func after_each() -> void:
	GameState.clear_player_position(_client_id())
	super()


func _run(delta: float) -> void:
	var run: Vector3 = RUN_TOWARD * _monster.archetype.run_speed
	_monster.drive(run, MonsterMotor.yaw_of(RUN_TOWARD), delta)


## A round the client fires at its copy's hitbox in MonsterPose slot `slot`
## as drawn this tick, from square to the run (where the host is told it
## stands). It goes next tick, against the poses drawn now (they are what its
## first step meets), so it is stamped with next tick's stamp.
func _round_at_the_drawn(slot: int = MonsterPose.THROAT) -> Shot:
	assert_eq(_copy.pose_time, _client_motion.view_time(), "the copy is posed at the view")
	var drawn: Hitbox = _copy.hitboxes.get_hitbox(slot)
	var aim: Vector3 = WorldOrigin.to_world(drawn.global_position)
	var feet: Vector3 = Vector3(aim.x, 0.0, RUN_FROM.z + SHOOTER_DISTANCE)
	GameState.set_player_position(_client_id(), feet)
	var eye: Vector3 = feet + Vector3.UP * EYE_HEIGHT
	var fired: float = _client_lag.stamp() + 1.0 / Engine.physics_ticks_per_second
	return Shot.create(eye, eye.direction_to(aim), fired, RIFLE, _client_id())


## The client claims `shot` struck the throat, CLAIM_LATENCY after firing it.
func _claim(shot: Shot) -> void:
	await wait_physics_frames(roundi(CLAIM_LATENCY * Engine.physics_ticks_per_second))
	_client_combat._submit_hit_claim.rpc_id(
		HOST, _monster.get_target_id(), THROAT, shot.origin, shot.direction, shot.fire_time,
		RIFLE.id,
	)


func _verdict_name(verdict: HitValidator.Verdict) -> String:
	return HitValidator.Verdict.keys()[verdict]


func test_a_claim_on_the_throat_where_the_client_drew_it_is_judged_there() -> void:
	var met: Array[float] = []
	var note: Callable = func(_a: float, _z: StringName, _d: Vector3) -> void:
		met.append(_monster.damageable.hit_met_at)
	_monster.damageable.hit_taken.connect(note)
	var shot: Shot = _round_at_the_drawn()
	await _claim(shot)
	var health: float = _monster.archetype.max_health
	var hurt: Callable = func() -> bool: return _monster.damageable.health < health
	assert_true(await _until(hurt), "the claim was accepted")
	assert_signal_not_emitted(Combat, "claim_rejected")
	# The host's hit says when the round met the pose it was judged on: the
	# client's view, not the tick the claim came in.
	var age: float = Combat.lag_compensation.pose_age_for(_client_id(), shot.fire_time)
	assert_eq(met.size(), 1, "one hit taken on the host")
	if met.size() == 1:
		assert_almost_eq(met[0], shot.fire_time - age, 2.0 / Engine.physics_ticks_per_second)
	assert_true(is_nan(_monster.damageable.hit_met_at), "and only while it is taken")
	var after: float = health - RIFLE.damage * 2.5
	assert_eq(_monster.damageable.health, after, "the throat's ×2.5, on the host")
	var told: Callable = func() -> bool: return _copy.damageable.health == after
	assert_true(await _until(told), "and on the client")
	var context: ClaimContext = Combat.lag_compensation.context_for(
		_client_id(), _monster.damageable, THROAT, shot
	)
	assert_eq(_verdict_name(HitValidator.judge(context).verdict), "ACCEPTED", "rewound")
	var throat_now: Vector3 = _monster.hitboxes.get_hitbox(MonsterPose.THROAT).global_position
	var line: Vector3 = Geometry3D.get_closest_point_to_segment(
		throat_now, shot.origin, shot.origin + shot.direction * RIFLE.max_range
	)
	var reach: float = _monster.hitboxes.get_hitbox(MonsterPose.THROAT).radius
	var missed_by: float = throat_now.distance_to(line)
	gut.p("Unrewound, the round passes the throat %.2f m off (reach %.2f m)" % [
		missed_by, reach + HitValidator.AIM_TOLERANCE
	])
	assert_gt(missed_by, reach + HitValidator.AIM_TOLERANCE, "it has run on")
	context.history = null
	assert_ne(_verdict_name(HitValidator.judge(context).verdict), "ACCEPTED", "unrewound")


func test_a_claim_on_a_corpse_is_refused() -> void:
	var id: int = _monster.get_target_id()
	Combat.damage_target(id, KILLING_BLOW, &"body", HOST)
	var dead: Callable = func() -> bool: return not _copy.damageable.is_alive()
	assert_true(await _until(dead), "dead on the client too")
	await _claim(_round_at_the_drawn())
	assert_eq(await _refusal(), "TARGET_DEAD")


## Side on, the head and the chest lie within the throat's reach (radius,
## tolerance and a run's velocity slack): only the zone the round truly met
## counts.
func test_a_head_hit_claimed_as_the_throat_is_refused() -> void:
	await _claim(_round_at_the_drawn(MonsterPose.HEAD))
	assert_eq(await _refusal(), "WRONG_ZONE", "the head is not the throat")
	assert_eq(_monster.damageable.health, _monster.archetype.max_health, "no damage")


func test_a_chest_hit_claimed_as_the_throat_is_refused() -> void:
	await _claim(_round_at_the_drawn(MonsterPose.CHEST))
	assert_eq(await _refusal(), "WRONG_ZONE", "the chest is not the throat")
	assert_eq(_monster.damageable.health, _monster.archetype.max_health, "no damage")


## The verdict's name of the client's first refused claim; empty if none came.
func _refusal() -> String:
	var refused: Callable = func() -> bool:
		return get_signal_emit_count(Combat, "claim_rejected") > 0
	if not await _until(refused):
		return ""
	var rejected: Array = get_signal_parameters(Combat, "claim_rejected")
	assert_eq(rejected[0], _client_id())
	return _verdict_name(rejected[1])
