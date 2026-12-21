extends GutTest
## HitValidator.judge: the whole judgement of one claim from a ClaimContext,
## against a target dummy standing in front of the shooter.

const DUMMY_SCENE: PackedScene = preload("res://src/enemies/target_dummy.tscn")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
const DUMMY_DISTANCE: float = 10.0
const EYE_HEIGHT: float = 1.6
const SETTINGS: LagCompensationSettings = preload("res://src/net/default_lag_compensation.tres")
const SHOOTER: int = 7
## Host session time when the judge tests' claims are judged, s.
const NOW: float = 50.0
## How long before NOW the judge tests' rounds were fired, s.
const SINCE_FIRED: float = 0.05

var _head: Hitbox
var _body: Hitbox
var _origin: Vector3 = Vector3(0.0, EYE_HEIGHT, 0.0)


func before_each() -> void:
	var dummy: Node3D = DUMMY_SCENE.instantiate()
	add_child_autofree(dummy)
	dummy.global_position = Vector3(0.0, 0.0, -DUMMY_DISTANCE)
	var damageable: Damageable = dummy.get_node("Damageable")
	_head = damageable.get_hitboxes(&"head")[0]
	_body = damageable.get_hitboxes(&"body")[0]
	await wait_physics_frames(2)


func _aim_at(hitbox: Hitbox, from: Vector3 = _origin) -> Vector3:
	return from.direction_to(hitbox.global_position)


func _context(zone: StringName, aim: Vector3) -> ClaimContext:
	var context: ClaimContext = ClaimContext.new()
	context.peer_id = SHOOTER
	context.target = _head.damageable
	context.zone = zone
	context.shot = Shot.create(
		WorldOrigin.to_world(_origin), _origin.direction_to(aim), NOW - SINCE_FIRED, RIFLE, SHOOTER
	)
	context.now = NOW
	context.settings = SETTINGS
	context.limiter = ClaimRateLimiter.new()
	context.shooter_position = WorldOrigin.to_world(Vector3.ZERO)
	context.has_shooter = true
	return context


func _judged(context: ClaimContext) -> String:
	return HitValidator.Verdict.keys()[HitValidator.judge(context).verdict]


func _name(verdict: HitValidator.Verdict) -> String:
	return HitValidator.Verdict.keys()[verdict]


func _spend_budget(limiter: ClaimRateLimiter, fired: float) -> void:
	for shot: int in roundi(ClaimRateLimiter.BURST_SHOTS):
		limiter.allow(SHOOTER, RIFLE.seconds_per_shot(), fired)


func test_judge_reports_the_first_failing_check_in_order() -> void:
	# Every check fails at first; each is mended in turn, in judging order.
	var context: ClaimContext = _context(&"tail", _origin + Vector3.BACK)
	var damageable: Damageable = _head.damageable
	var fired: float = context.shot.fire_time
	context.shot.weapon = null
	context.target = null
	context.has_shooter = false
	context.shot.direction *= 5.0
	context.shooter_position = Vector3(50.0, 0.0, 0.0)
	context.shot.fire_time = NOW + 1.0
	_spend_budget(context.limiter, fired)
	damageable.set_health(0.0)
	assert_eq(_judged(context), _name(HitValidator.Verdict.UNKNOWN_WEAPON))
	context.shot.weapon = RIFLE
	assert_eq(_judged(context), _name(HitValidator.Verdict.UNKNOWN_TARGET))
	context.target = damageable
	assert_eq(_judged(context), _name(HitValidator.Verdict.TARGET_DEAD))
	damageable.set_health(damageable.max_health)
	assert_eq(_judged(context), _name(HitValidator.Verdict.UNKNOWN_ZONE))
	context.zone = &"head"
	assert_eq(_judged(context), _name(HitValidator.Verdict.UNKNOWN_SHOOTER))
	context.has_shooter = true
	assert_eq(_judged(context), _name(HitValidator.Verdict.BAD_VECTOR))
	context.shot.direction = context.shot.direction.normalized()
	assert_eq(_judged(context), _name(HitValidator.Verdict.ORIGIN_MISMATCH))
	context.shooter_position = WorldOrigin.to_world(Vector3.ZERO)
	assert_eq(_judged(context), _name(HitValidator.Verdict.BAD_TIME))
	context.shot.fire_time = fired
	assert_eq(_judged(context), _name(HitValidator.Verdict.TOO_FAST), "rate before geometry")
	context.limiter = ClaimRateLimiter.new()
	assert_eq(_judged(context), _name(HitValidator.Verdict.OFF_AIM), "fired away from it")
	context.shot.direction = _aim_at(_head)
	assert_eq(_judged(context), _name(HitValidator.Verdict.ACCEPTED))


func test_judge_spends_the_rate_budget_only_on_claims_that_reach_it() -> void:
	var context: ClaimContext = _context(&"head", _head.global_position)
	var fired: float = context.shot.fire_time
	context.shot.fire_time = NOW + 1.0
	for attempt: int in 10:
		assert_eq(_judged(context), _name(HitValidator.Verdict.BAD_TIME))
	context.shot.fire_time = fired
	for attempt: int in roundi(ClaimRateLimiter.BURST_SHOTS):
		assert_eq(_judged(context), _name(HitValidator.Verdict.ACCEPTED), "the burst is untouched")
	assert_eq(_judged(context), _name(HitValidator.Verdict.TOO_FAST))


func test_judge_without_history_names_the_hitbox_the_round_met() -> void:
	var head: HitValidator.Judgement = HitValidator.judge(_context(&"head", _head.global_position))
	assert_eq(head.verdict, HitValidator.Verdict.ACCEPTED)
	assert_eq(head.hitbox, _head)
	var context: ClaimContext = _context(&"body", _body.global_position)
	context.history = PositionHistory.new(2, SETTINGS.history_capacity(60))
	var body: HitValidator.Judgement = HitValidator.judge(context)
	assert_eq(body.verdict, HitValidator.Verdict.ACCEPTED, "an empty history is no history")
	assert_eq(body.hitbox, _body)
	var miss: HitValidator.Judgement = HitValidator.judge(_context(&"head", _origin + Vector3.BACK))
	assert_eq(miss.verdict, HitValidator.Verdict.OFF_AIM)
	assert_null(miss.hitbox, "a refusal names no hitbox")


func test_judge_without_history_takes_the_zones_first_hitbox_that_accepts() -> void:
	var spare: Hitbox = Hitbox.new()
	spare.damageable = _head.damageable
	spare.zone = &"head"
	spare.damage_multiplier = 2.0
	spare.radius = _head.radius
	spare.position = _head.position + Vector3.RIGHT * 2.0
	_head.get_parent().add_child(spare)
	var context: ClaimContext = _context(&"head", spare.global_position)
	var judgement: HitValidator.Judgement = HitValidator.judge(context)
	assert_eq(judgement.verdict, HitValidator.Verdict.ACCEPTED)
	assert_eq(judgement.hitbox, spare, "the zone's first hitbox missed; the second was met")


func test_judge_with_history_judges_where_the_history_says_the_target_was() -> void:
	var moved: Vector3 = Vector3.RIGHT * 3.0
	var history: PositionHistory = PositionHistory.new(2, SETTINGS.history_capacity(60))
	var points: PackedVector3Array = PackedVector3Array([
		WorldOrigin.to_world(_body.global_position + moved),
		WorldOrigin.to_world(_head.global_position + moved),
	])
	for index: int in 61:
		history.record(
			NOW - (60 - index) / 60.0, points, PackedFloat32Array([_body.radius, _head.radius])
		)
	var where_it_stands: ClaimContext = _context(&"head", _head.global_position)
	where_it_stands.history = history
	assert_eq(_judged(where_it_stands), _name(HitValidator.Verdict.OFF_AIM))
	var where_it_was: ClaimContext = _context(&"head", _head.global_position + moved)
	where_it_was.history = history
	var judgement: HitValidator.Judgement = HitValidator.judge(where_it_was)
	assert_eq(judgement.verdict, HitValidator.Verdict.ACCEPTED)
	assert_eq(judgement.hitbox, _head)
