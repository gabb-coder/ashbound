extends GutTest
## LagCompensation on this peer, the host while offline: tick stamps, mover
## histories and the host's own rounds judged against them. Pose-age
## reports, trails and claim contexts are in test_claim_context.gd; reports
## crossing a real connection in test_motion_view.gd.

const RAIL_SCENE: PackedScene = preload("res://tests/support/rail_mover.tscn")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
const HOST: int = NetManager.HOST_PEER_ID
const SHOOTER: int = 7
const RAIL_AT: Vector3 = Vector3(0.0, 0.0, -12.0)
const EYE: Vector3 = Vector3(0.0, 1.6, 0.0)
const TICKS: int = 20
## A second body-zone hitbox, weaker than the first: where it sits on the
## rail (m) and its damage multiplier.
const LIMB_AT: Vector3 = Vector3(0.6, 0.4, 0.0)
const LIMB_MULTIPLIER: float = 0.5
## How far a stamp may sit from the session clock (re-anchoring, bursts), s.
const STAMP_SLACK: float = 0.1
## A physics priority that runs after every other node in a tick.
const LAST_IN_TICK: int = 1 << 30
## The local origin moved off the canonical one, as past 512 m, m.
const SHIFTED_ORIGIN: Vector3i = Vector3i(600, 0, -600)

var _lag: LagCompensation


## A scene node: each tick, after the rail moves, notes the stamp and its head.
class PoseReader:
	extends Node
	var head: Hitbox
	var stamps: PackedFloat64Array = PackedFloat64Array()
	var heads: PackedVector3Array = PackedVector3Array()

	func _physics_process(_delta: float) -> void:
		stamps.append(Combat.lag_compensation.stamp())
		heads.append(WorldOrigin.to_world(head.global_position))


func before_each() -> void:
	WorldOrigin.reset()
	_lag = Combat.lag_compensation
	_lag.clear()
	Combat.forget_peer(HOST)
	Combat.forget_peer(SHOOTER)
	watch_signals(Combat)


func after_each() -> void:
	Combat.forget_peer(HOST)
	Combat.forget_peer(SHOOTER)
	GameState.clear_player_position(HOST)
	GameState.clear_player_position(SHOOTER)
	NetManager.clock.reset()
	WorldOrigin.reset()


func _rail(at: Vector3 = RAIL_AT) -> RailMover:
	var rail: RailMover = RAIL_SCENE.instantiate()
	rail.position = at
	add_child_autofree(rail)
	return rail


func _damageable(rail: RailMover) -> Damageable:
	return rail.get_node("Damageable")


func _hitbox(rail: RailMover, zone: StringName) -> Hitbox:
	return _damageable(rail).get_hitboxes(zone)[0]


func _shot(at: Vector3, fire_time: float, shooter: int = SHOOTER) -> Shot:
	return Shot.create(WorldOrigin.to_world(EYE), EYE.direction_to(at), fire_time, RIFLE, shooter)


func test_the_stamp_moves_on_every_tick_and_follows_the_session_clock() -> void:
	var stamps: PackedFloat64Array = PackedFloat64Array()
	for tick: int in TICKS:
		await wait_physics_frames(1)
		stamps.append(_lag.stamp())
	var least_step: float = TickClock.MIN_STEP_TICKS / Engine.physics_ticks_per_second
	for index: int in range(1, stamps.size()):
		assert_gte(stamps[index] - stamps[index - 1], least_step - 1e-9, "tick %d moved on" % index)
	assert_almost_eq(_lag.stamp(), NetManager.session_time(), STAMP_SLACK)
	assert_almost_eq(_lag.pose_stamp() - _lag.stamp(), 1.0 / Engine.physics_ticks_per_second, 1e-9)


func test_a_step_back_in_the_session_clock_restarts_the_stamps() -> void:
	await wait_physics_frames(2)
	var now: float = NetManager.local_time()
	NetManager.clock.add_answer(now, now - 5.0, now)
	await wait_physics_frames(2)
	assert_almost_eq(_lag.stamp(), NetManager.session_time(), STAMP_SLACK, "not crawling")


## Canonical, so it means the same after the local origin moves.
func test_a_mover_gets_a_canonical_history_of_every_hitbox_when_it_enters() -> void:
	WorldOrigin.offset = SHIFTED_ORIGIN
	var rail: RailMover = _rail()
	rail.speed = 0.0
	var id: int = _damageable(rail).target_id
	await wait_physics_frames(3)
	assert_eq(_lag.history_of(id).channels(), 2)
	var history: PositionHistory = _lag.history_of(id)
	var points: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	history.sample(history.newest_time(), points, radii)
	assert_eq(radii, PackedFloat32Array([0.5, 0.2]), "body then head, in channel order")
	var head: Vector3 = WorldOrigin.to_world(_hitbox(rail, &"head").global_position)
	assert_almost_eq(points[1], head, Vector3.ONE * 1e-4, "canonical")
	rail.free()
	assert_null(_lag.history_of(id), "dropped when the mover goes")


## Recorded at the start of each tick, before anything moves: the entry at a
## tick's stamp is where the rail was put the tick before, which is what
## queries meet during that tick. The rail itself moves on that tick's stamp.
func test_a_history_holds_the_pose_queries_meet_at_each_stamp() -> void:
	var rail: RailMover = _rail()
	var reader: PoseReader = PoseReader.new()
	reader.head = _hitbox(rail, &"head")
	reader.process_physics_priority = LAST_IN_TICK
	add_child_autofree(reader)
	await wait_physics_frames(TICKS)
	var history: PositionHistory = _lag.history_of(_damageable(rail).target_id)
	var points: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	var checked: int = 0
	for tick: int in range(1, reader.stamps.size() - 1):
		history.sample(reader.stamps[tick + 1], points, radii)
		assert_almost_eq(points[1], reader.heads[tick], Vector3.ONE * 1e-4, "tick %d" % tick)
		var head_up: Vector3 = reader.heads[tick] - rail.rail_position(reader.stamps[tick])
		assert_almost_eq(head_up, reader.head.position, Vector3.ONE * 1e-4, "on this tick's stamp")
		checked += 1
	assert_gt(checked, TICKS / 2)
	assert_gt(reader.heads[1].distance_to(reader.heads[2]), 0.01, "the rail moves every tick")
	assert_null(_lag.history_of(12345), "static targets have none")


func test_movers_near_the_line_of_fire_are_checked_as_shields() -> void:
	var target: RailMover = _rail()
	var near: RailMover = _rail(Vector3(1.0, 0.0, -6.0))
	var far: RailMover = _rail(Vector3(20.0, 0.0, -6.0))
	for rail: RailMover in [target, near, far]:
		rail.speed = 0.0
	await wait_physics_frames(3)
	var context: ClaimContext = _lag.context_for(
		HOST, _damageable(target), &"head", _shot(RAIL_AT, NetManager.session_time(), HOST)
	)
	assert_eq(context.history, _lag.history_of(_damageable(target).target_id))
	assert_eq(context.others.size(), 1, "the far one is left out")
	assert_eq(context.others[0], _lag.history_of(_damageable(near).target_id))


## A corpse lets rounds through on every peer, so it shields nothing behind
## it.
func test_a_dead_mover_on_the_line_of_fire_shields_nothing() -> void:
	var target: RailMover = _rail()
	var corpse: RailMover = _rail(RAIL_AT * 0.5)
	for rail: RailMover in [target, corpse]:
		rail.speed = 0.0
	GameState.set_player_position(HOST, Vector3.ZERO)
	await wait_physics_frames(3)
	var head: Hitbox = _hitbox(target, &"head")
	var shot: Shot = _shot(head.global_position, NetManager.session_time(), HOST)
	var names: Array = HitValidator.Verdict.keys()
	var alive: ClaimContext = _lag.context_for(HOST, _damageable(target), &"head", shot)
	assert_eq(names[HitValidator.judge(alive).verdict], "SHIELDED", "alive, it stands in the way")
	_damageable(corpse).set_health(0.0)
	await wait_physics_frames(2)
	var dead: ClaimContext = _lag.context_for(HOST, _damageable(target), &"head", shot)
	assert_eq(dead.others.size(), 0, "a corpse is no shield")
	assert_eq(names[HitValidator.judge(dead).verdict], "ACCEPTED")


func test_the_hosts_own_round_strikes_a_moving_rail_where_it_was_seen() -> void:
	var rail: RailMover = _rail()
	GameState.set_player_position(HOST, Vector3.ZERO)
	await wait_physics_frames(TICKS)
	var head: Hitbox = _hitbox(rail, &"head")
	var health: float = _damageable(rail).health
	var shot: Shot = _shot(head.global_position, NetManager.session_time(), HOST)
	Combat.rounds.launch(shot, [], true)
	await wait_physics_frames(3)
	assert_signal_not_emitted(Combat, "claim_rejected")
	assert_eq(_damageable(rail).health, health - RIFLE.damage * head.damage_multiplier)
	assert_not_null(_lag.history_of(_damageable(rail).target_id), "judged by rewinding it")


## A zone can have several hitboxes: damage follows the one the round met,
## not the zone's first.
func test_judgement_names_the_hitbox_met_and_damage_uses_its_multiplier() -> void:
	var rail: RailMover = _rail()
	var limb: Hitbox = Hitbox.new()
	limb.damageable = _damageable(rail)
	limb.damage_multiplier = LIMB_MULTIPLIER
	limb.radius = 0.2
	limb.position = LIMB_AT
	rail.add_child(limb)
	GameState.set_player_position(HOST, Vector3.ZERO)
	await wait_physics_frames(TICKS)
	var damageable: Damageable = _damageable(rail)
	var shot: Shot = _shot(limb.global_position, NetManager.session_time(), HOST)
	var judgement: HitValidator.Judgement = HitValidator.judge(
		_lag.context_for(HOST, damageable, &"body", shot)
	)
	assert_eq(judgement.verdict, HitValidator.Verdict.ACCEPTED)
	assert_eq(judgement.hitbox, limb)
	var health: float = damageable.health
	Combat._process_claim(
		HOST, damageable.target_id, &"body", shot.origin, shot.direction, shot.fire_time, RIFLE.id
	)
	assert_eq(damageable.health, health - RIFLE.damage * LIMB_MULTIPLIER)
