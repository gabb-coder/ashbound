extends GutTest
## Claims judged on this peer, which is the host while offline. Claims that
## travel between processes are covered by tests/manual/combat_smoke.sh.

const DUMMY_SCENE: PackedScene = preload("res://src/enemies/target_dummy.tscn")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
const DUMMY_DISTANCE: float = 10.0
const HEAD: StringName = &"head"
const BODY: StringName = &"body"
const SHOOTER: int = 7
const STRANGER: int = 8
const SHOOTER_FEET: Vector3 = Vector3.ZERO
## How long ago test rounds were fired, s: long enough to have flown.
const SINCE_FIRED: float = 0.05

var _damageable: Damageable
var _origin: Vector3 = Vector3(0.0, 1.6, 0.0)
var _rejections: Array[HitValidator.Verdict] = []


func before_each() -> void:
	WorldOrigin.reset()
	Combat.forget_peer(SHOOTER)
	Combat.forget_peer(NetManager.HOST_PEER_ID)
	_rejections.clear()
	Combat.claim_rejected.connect(_on_claim_rejected)
	var dummy: Node3D = DUMMY_SCENE.instantiate()
	add_child_autofree(dummy)
	dummy.global_position = Vector3(0.0, 0.0, -DUMMY_DISTANCE)
	_damageable = dummy.get_node("Damageable")
	# The host has to know where a shooter is before it accepts their claims.
	GameState.set_player_position(SHOOTER, SHOOTER_FEET)
	await wait_physics_frames(2)


func after_each() -> void:
	Combat.claim_rejected.disconnect(_on_claim_rejected)
	GameState.clear_player_position(SHOOTER)
	GameState.clear_player_position(NetManager.HOST_PEER_ID)
	WorldOrigin.reset()


func _on_claim_rejected(_peer_id: int, verdict: HitValidator.Verdict) -> void:
	_rejections.append(verdict)


func _hitbox(zone: StringName) -> Hitbox:
	return _damageable.get_hitboxes(zone)[0]


func _fired_just_now() -> float:
	return NetManager.session_time() - SINCE_FIRED


## Sends a claim the way a remote peer's RPC would arrive on the host.
func _claim(
	zone: StringName, weapon_id: StringName = RIFLE.id, target_id: int = _damageable.target_id
) -> void:
	var aim_point: Vector3 = _hitbox(zone if zone in [HEAD, BODY] else BODY).global_position
	Combat._process_claim(
		SHOOTER, target_id, zone, WorldOrigin.to_world(_origin),
		_origin.direction_to(aim_point), _fired_just_now(), weapon_id,
	)


func test_body_hit_deals_weapon_damage() -> void:
	watch_signals(EventBus)
	_claim(BODY)
	assert_eq(_damageable.health, _damageable.max_health - RIFLE.damage)
	assert_signal_emitted_with_parameters(
		EventBus, "damage_dealt", [_damageable.target_id, RIFLE.damage, BODY, SHOOTER]
	)
	assert_eq(_rejections, [])


func test_head_hit_is_multiplied() -> void:
	_claim(HEAD)
	assert_eq(_damageable.health, _damageable.max_health - RIFLE.damage * 2.0)


func test_damage_uses_the_hosts_weapon_data_not_the_claim() -> void:
	_claim(BODY, &"made_up_cannon")
	assert_eq(_damageable.health, _damageable.max_health)
	assert_eq(_rejections, [HitValidator.Verdict.UNKNOWN_WEAPON])


func test_unknown_target_and_zone_are_rejected() -> void:
	_claim(BODY, RIFLE.id, 123456)
	_claim(&"tail")
	assert_eq(_damageable.health, _damageable.max_health)
	assert_eq(
		_rejections,
		[HitValidator.Verdict.UNKNOWN_TARGET, HitValidator.Verdict.UNKNOWN_ZONE],
	)


func test_geometry_check_failures_are_rejected() -> void:
	Combat._process_claim(
		SHOOTER, _damageable.target_id, HEAD, _origin, Vector3.BACK, _fired_just_now(), RIFLE.id
	)
	assert_eq(_damageable.health, _damageable.max_health)
	assert_eq(_rejections, [HitValidator.Verdict.OFF_AIM])


func test_claim_origin_is_read_as_a_world_position() -> void:
	WorldOrigin.offset = Vector3i(4096, 0, -2048)
	GameState.set_player_position(SHOOTER, WorldOrigin.to_world(SHOOTER_FEET))
	_claim(HEAD)
	assert_eq(_damageable.health, _damageable.max_health - RIFLE.damage * 2.0)
	Combat._process_claim(
		SHOOTER, _damageable.target_id, HEAD, _origin,
		_origin.direction_to(_hitbox(HEAD).global_position), _fired_just_now(), RIFLE.id,
	)
	assert_eq(_rejections, [HitValidator.Verdict.ORIGIN_MISMATCH], "local coordinates are refused")


func test_claim_from_far_away_from_the_shooter_is_rejected() -> void:
	var elsewhere: Vector3 = _origin + Vector3(HitValidator.ORIGIN_TOLERANCE + 2.0, 0.0, 0.0)
	Combat._process_claim(
		SHOOTER, _damageable.target_id, HEAD, elsewhere,
		elsewhere.direction_to(_hitbox(HEAD).global_position), _fired_just_now(), RIFLE.id,
	)
	assert_eq(_damageable.health, _damageable.max_health)
	assert_eq(_rejections, [HitValidator.Verdict.ORIGIN_MISMATCH])


func test_claim_from_a_peer_with_no_known_position_is_rejected() -> void:
	Combat._process_claim(
		STRANGER, _damageable.target_id, HEAD, _origin,
		_origin.direction_to(_hitbox(HEAD).global_position), _fired_just_now(), RIFLE.id,
	)
	assert_eq(_damageable.health, _damageable.max_health)
	assert_eq(_rejections, [HitValidator.Verdict.UNKNOWN_SHOOTER])


func test_killing_blow_announces_the_kill_and_stops_at_zero() -> void:
	watch_signals(EventBus)
	_damageable.set_health(RIFLE.damage)
	_claim(HEAD)
	assert_eq(_damageable.health, 0.0)
	assert_signal_emitted_with_parameters(
		EventBus, "enemy_killed",
		[_damageable.target_id, SHOOTER, Vector3(0.0, 0.0, -DUMMY_DISTANCE)],
	)


func test_dead_target_rejects_further_claims() -> void:
	_damageable.set_health(0.0)
	_claim(BODY)
	assert_eq(_rejections, [HitValidator.Verdict.TARGET_DEAD])


func test_flood_of_claims_is_cut_off() -> void:
	_damageable.max_health = 10000.0
	_damageable.set_health(10000.0)
	for _attempt: int in 20:
		_claim(BODY)
	var accepted: int = roundi((10000.0 - _damageable.health) / RIFLE.damage)
	assert_between(accepted, 4, 5, "only the burst allowance gets through at once")
	assert_eq(_rejections.count(HitValidator.Verdict.TOO_FAST), 20 - accepted)


func test_a_burst_of_honest_claims_delivered_all_at_once_is_accepted() -> void:
	_damageable.max_health = 10000.0
	_damageable.set_health(10000.0)
	var aim: Vector3 = _origin.direction_to(_hitbox(BODY).global_position)
	var newest: float = _fired_just_now()
	for shot: int in 12:
		var fired_at: float = newest - (11 - shot) * RIFLE.seconds_per_shot()
		Combat._process_claim(
			SHOOTER, _damageable.target_id, BODY, WorldOrigin.to_world(_origin), aim,
			fired_at, RIFLE.id,
		)
	assert_eq(_rejections, [] as Array[HitValidator.Verdict], "none is turned down as too fast")
	assert_almost_eq(_damageable.health, 10000.0 - 12.0 * RIFLE.damage, 0.001)


func test_restore_target_returns_full_health() -> void:
	_damageable.set_health(0.0)
	Combat.restore_target(_damageable.target_id)
	assert_eq(_damageable.health, _damageable.max_health)


func test_local_claim_goes_straight_to_validation_when_host() -> void:
	var aim: Vector3 = _origin.direction_to(_hitbox(HEAD).global_position)
	var shot: Shot = Shot.create(_origin, aim, _fired_just_now(), RIFLE, NetManager.HOST_PEER_ID)
	GameState.set_player_position(NetManager.HOST_PEER_ID, SHOOTER_FEET)
	Combat.claim_hit(_hitbox(HEAD), shot)
	assert_eq(_damageable.health, _damageable.max_health - RIFLE.damage * 2.0)


func test_claims_with_an_impossible_fire_time_are_rejected() -> void:
	var aim: Vector3 = _origin.direction_to(_hitbox(HEAD).global_position)
	var now: float = NetManager.session_time()
	for fire_time: float in [now + 5.0, now - 60.0, NAN]:
		Combat._process_claim(
			SHOOTER, _damageable.target_id, HEAD, _origin, aim, fire_time, RIFLE.id
		)
	assert_eq(_damageable.health, _damageable.max_health)
	assert_eq(
		_rejections,
		[
			HitValidator.Verdict.BAD_TIME,
			HitValidator.Verdict.BAD_TIME,
			HitValidator.Verdict.BAD_VECTOR,
		],
	)


func test_the_target_is_told_which_way_the_blow_came_from() -> void:
	watch_signals(_damageable)
	_claim(HEAD)
	var parameters: Array = get_signal_parameters(_damageable, "hit_taken")
	assert_eq(parameters[0], RIFLE.damage * 2.0)
	assert_eq(parameters[1], HEAD)
	var aim: Vector3 = _origin.direction_to(_hitbox(HEAD).global_position)
	assert_almost_eq(parameters[2], aim, Vector3.ONE * 0.0001)


func test_this_peers_own_round_striking_a_hitbox_is_claimed_when_it_lands() -> void:
	GameState.set_player_position(NetManager.HOST_PEER_ID, SHOOTER_FEET)
	var aim: Vector3 = _origin.direction_to(_hitbox(BODY).global_position)
	var shot: Shot = Shot.create(
		_origin, aim, NetManager.session_time(), RIFLE, NetManager.HOST_PEER_ID
	)
	Combat.rounds.launch(shot, [], true)
	assert_eq(_damageable.health, _damageable.max_health - RIFLE.damage, "10 m: lands at once")


func test_another_peers_round_is_drawn_but_never_claimed_here() -> void:
	var aim: Vector3 = _origin.direction_to(_hitbox(BODY).global_position)
	var shot: Shot = Shot.create(_origin, aim, NetManager.session_time(), RIFLE, SHOOTER)
	watch_signals(Combat.rounds)
	Combat.rounds.launch(shot, [], false)
	assert_signal_emitted(Combat.rounds, "round_landed")
	assert_eq(_damageable.health, _damageable.max_health)


## A scene loaded at startup enters the tree before any autoload is ready,
## and the movers in it register with Combat's children as they enter: so
## those children must exist from the moment Combat is made.
func test_combat_has_its_children_before_it_is_ready() -> void:
	var fresh: Node = load("res://src/autoload/combat.gd").new()
	assert_not_null(fresh.lag_compensation)
	assert_not_null(fresh.motion)
	var names: Array = fresh.get_children().map(func(child: Node) -> StringName: return child.name)
	var in_order: Array = [
		&"LagCompensation", &"Motion", &"Rounds", &"Impacts", &"PlayerHealth", &"Enemies"
	]
	assert_eq(names, in_order, "in tick order")
	assert_not_null(fresh.player_health)
	fresh.free()
