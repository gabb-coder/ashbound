extends GutTest
## LagCompensation's side of a claim on this peer, the host while offline:
## the pose age each peer reported, where its trail says it fired from, and
## the ClaimContext built from them.

const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
const HOST: int = NetManager.HOST_PEER_ID
const SHOOTER: int = 7
## Where the claims' rounds are aimed, m.
const AIM_AT: Vector3 = Vector3(0.0, 0.0, -12.0)
const EYE: Vector3 = Vector3(0.0, 1.6, 0.0)

var _lag: LagCompensation


func before_each() -> void:
	WorldOrigin.reset()
	_lag = Combat.lag_compensation
	_lag.clear()
	Combat.forget_peer(HOST)
	Combat.forget_peer(SHOOTER)


func after_each() -> void:
	Combat.forget_peer(HOST)
	Combat.forget_peer(SHOOTER)
	GameState.clear_player_position(HOST)
	GameState.clear_player_position(SHOOTER)
	NetManager.clock.reset()
	WorldOrigin.reset()


func _shot(at: Vector3, fire_time: float, shooter: int = SHOOTER) -> Shot:
	return Shot.create(WorldOrigin.to_world(EYE), EYE.direction_to(at), fire_time, RIFLE, shooter)


func test_own_shots_meet_poses_of_no_age_and_a_silent_peers_the_least() -> void:
	assert_eq(_lag.pose_age_for(NetManager.local_peer_id(), NetManager.session_time()), 0.0)
	assert_eq(_lag.pose_age_for(SHOOTER, 10.0), _lag.settings.min_pose_age)


func test_the_report_in_force_at_the_fire_time_is_used() -> void:
	_lag._accept_pose_age(SHOOTER, 10.0, 0.10)
	_lag._accept_pose_age(SHOOTER, 11.0, 0.20)
	_lag._accept_pose_age(SHOOTER, 12.0, 0.30)
	assert_almost_eq(_lag.pose_age_for(SHOOTER, 11.5), 0.20, 1e-6)
	assert_almost_eq(_lag.pose_age_for(SHOOTER, 12.0), 0.30, 1e-6)
	assert_almost_eq(_lag.pose_age_for(SHOOTER, 50.0), 0.30, 1e-6)
	assert_almost_eq(_lag.pose_age_for(SHOOTER, 9.0), 0.10, 1e-6, "before every report: the oldest")
	for index: int in _lag.settings.pose_age_reports_kept:
		_lag._accept_pose_age(SHOOTER, 20.0 + index, 0.25)
	assert_almost_eq(_lag.pose_age_for(SHOOTER, 9.0), 0.25, 1e-6, "only the newest are kept")


func test_reports_are_clamped_and_bad_or_local_ones_dropped() -> void:
	_lag._accept_pose_age(SHOOTER, 1.0, 0.001)
	assert_almost_eq(_lag.pose_age_for(SHOOTER, 1.0), _lag.settings.min_pose_age, 1e-6)
	_lag._accept_pose_age(SHOOTER, 2.0, 5.0)
	assert_almost_eq(_lag.pose_age_for(SHOOTER, 2.0), _lag.settings.max_pose_age, 1e-6)
	_lag._accept_pose_age(SHOOTER, 3.0, NAN)
	_lag._accept_pose_age(SHOOTER, INF, 0.2)
	assert_almost_eq(_lag.pose_age_for(SHOOTER, 99.0), _lag.settings.max_pose_age, 1e-6)
	_lag._accept_pose_age(HOST, 1.0, 0.2)
	_lag._accept_pose_age(0, 1.0, 0.2)
	assert_eq(_lag.pose_age_for(HOST, 1.0), 0.0)
	assert_false(_lag._report_times.has(HOST) or _lag._report_times.has(0))


func test_forgetting_a_peer_drops_its_reports_and_trail() -> void:
	_lag._accept_pose_age(SHOOTER, 1.0, 0.2)
	_lag.record_player(SHOOTER, 1.0, Vector3.ONE, 1.8)
	Combat.forget_peer(SHOOTER)
	assert_eq(_lag.pose_age_for(SHOOTER, 1.0), _lag.settings.min_pose_age)
	var trail: Dictionary = _lag.trails.sample(SHOOTER, 1.0)
	assert_eq(trail[PlayerTrails.COVERAGE], PositionHistory.Coverage.EMPTY)


func test_the_claim_context_takes_the_shooter_from_its_trail_when_it_covers_the_shot() -> void:
	GameState.set_player_position(SHOOTER, Vector3(50.0, 0.0, 0.0))
	_lag.record_player(SHOOTER, 10.0, Vector3(1.0, 0.0, 0.0), 1.8)
	_lag.record_player(SHOOTER, 10.05, Vector3(2.0, 0.0, 0.0), 1.8)
	var inside: ClaimContext = _lag.context_for(SHOOTER, null, &"head", _shot(AIM_AT, 10.025))
	assert_almost_eq(inside.shooter_position, Vector3(1.5, 0.0, 0.0), Vector3.ONE * 1e-4)
	assert_true(inside.has_shooter)
	var just_past: ClaimContext = _lag.context_for(SHOOTER, null, &"head", _shot(AIM_AT, 10.12))
	assert_eq(just_past.shooter_position, Vector3(2.0, 0.0, 0.0), "within the lead allowance")
	var too_far_past: ClaimContext = _lag.context_for(SHOOTER, null, &"head", _shot(AIM_AT, 10.2))
	assert_eq(too_far_past.shooter_position, Vector3(50.0, 0.0, 0.0), "latest report instead")
	var before: ClaimContext = _lag.context_for(SHOOTER, null, &"head", _shot(AIM_AT, 9.0))
	assert_eq(before.shooter_position, Vector3(50.0, 0.0, 0.0))


func test_the_claim_context_for_a_shooter_without_a_trail_uses_its_latest_report() -> void:
	GameState.set_player_position(SHOOTER, Vector3(3.0, 0.0, 0.0))
	_lag._accept_pose_age(SHOOTER, 5.0, 0.2)
	var context: ClaimContext = _lag.context_for(SHOOTER, null, &"body", _shot(AIM_AT, 6.0))
	assert_eq(context.shooter_position, Vector3(3.0, 0.0, 0.0))
	assert_almost_eq(context.pose_age, 0.2, 1e-6)
	assert_almost_eq(context.now, NetManager.session_time(), 0.01)
	assert_null(context.history)
	var stranger: ClaimContext = _lag.context_for(99, null, &"body", _shot(AIM_AT, 6.0, 99))
	assert_false(stranger.has_shooter)


## A shooter whose clock stepped back when it synced (it started before the
## host) sent its first states stamped ahead of every synced one. They must
## not hold its trail: it starts again from the first synced state.
func test_a_trail_left_ahead_by_a_clock_that_stepped_back_starts_again() -> void:
	GameState.set_player_position(SHOOTER, Vector3(50.0, 0.0, 0.0))
	_lag.record_player(SHOOTER, 14.0, Vector3.ZERO, 1.8)
	_lag.record_player(SHOOTER, 14.05, Vector3.ZERO, 1.8)
	_lag.record_player(SHOOTER, 10.0, Vector3(5.0, 0.0, 0.0), 1.8)
	_lag.record_player(SHOOTER, 10.05, Vector3(6.0, 0.0, 0.0), 1.8)
	assert_almost_eq(_lag.trails.newest_time(SHOOTER), 10.05, 1e-9, "synced states are kept")
	var synced: ClaimContext = _lag.context_for(SHOOTER, null, &"head", _shot(AIM_AT, 10.025))
	assert_almost_eq(synced.shooter_position, Vector3(5.5, 0.0, 0.0), Vector3.ONE * 1e-4)
	var early: ClaimContext = _lag.context_for(SHOOTER, null, &"head", _shot(AIM_AT, 14.02))
	assert_eq(early.shooter_position, Vector3(50.0, 0.0, 0.0), "the early states are gone")
