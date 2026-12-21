extends ClientCopyCase
## How a client copy draws movers: when it starts to, how far in the past
## (its view delay) and the pose age it reports to the host.

## Long enough for a pose-age report once the view delay is trusted, s.
const REPORT_SECONDS: float = 0.8
## Physics ticks long enough, once the clock syncs, for the snapshots that
## seed the view delay and the report that follows.
const REPORT_TICKS: int = 30
## How late the snapshots before a clock step were, s; how far the step moves
## the client's session clock, s; and how late, on the new clock, a snapshot
## taken in after it but before the next tick was, s.
const LATE_BEFORE_STEP: float = 0.02
const CLOCK_STEP: float = 0.1
const LATE_AFTER_STEP: float = 0.2


func test_the_client_reports_the_age_of_the_poses_its_rounds_meet() -> void:
	_host_mover(FIRST_ID)
	_replica(FIRST_ID)
	_sync_client_clock()
	await wait_seconds(REPORT_SECONDS)
	assert_true(_client_motion.view_delay.is_seeded())
	var expected: float = _client_motion.view_delay.current() + 1.0 / Engine.physics_ticks_per_second
	var reported: float = Combat.lag_compensation.pose_age_for(_client_id(), NetManager.session_time())
	assert_almost_eq(reported, expected, 0.01)
	assert_true(Combat.lag_compensation._report_times.has(_client_id()), "a report came in")
	assert_almost_eq(
		_client_motion.view_time(), _client_lag.stamp() - _client_motion.view_delay.current(), 1e-9
	)


## While the copy is drawn, the host must already hold the age of the poses
## it shows (within what the view delay slews between two reports), or it
## would judge a hit on them at another age. So it stays hidden and
## unhittable until then: not just until the clock syncs.
func test_the_clients_copy_is_drawn_only_at_the_pose_age_it_has_reported() -> void:
	_host_mover(FIRST_ID)
	var replica: Node3D = _replica(FIRST_ID)
	var hitbox: Hitbox = replica.get_node("Hitbox")
	await wait_seconds(STREAM_SECONDS)
	assert_gt(_client_motion.packets.size(), 3, "snapshots have come")
	assert_false(replica.visible)
	assert_eq(hitbox.collision_layer, 0)
	assert_false(Combat.lag_compensation._report_times.has(_client_id()), "no report yet")
	_sync_client_clock()
	var settings: RemoteViewSettings = _client_motion.settings
	var trail: float = settings.slew_up * settings.report_min_interval + settings.report_min_change
	var tick_seconds: float = 1.0 / Engine.physics_ticks_per_second
	var drawn_at_another_age: int = 0
	for tick: int in REPORT_TICKS:
		await wait_physics_frames(1)
		var drawn_age: float = _client_motion.view_delay.current() + tick_seconds
		var told: bool = absf(_client_motion._reported_age - drawn_age) <= trail
		if (replica.visible or hitbox.collision_layer != 0) and not told:
			drawn_at_another_age += 1
	assert_eq(drawn_at_another_age, 0, "never drawn at an age the host was not told")
	assert_true(replica.visible)
	assert_eq(hitbox.collision_layer, PhysicsLayers.HITBOX)


## A step moves the lateness of the snapshots timed before it. One taken in
## after it was timed on the new clock already, even when the tick that
## notices the step comes later, and must not move.
func test_a_clock_step_moves_only_the_lateness_timed_before_it() -> void:
	_sync_client_clock()
	await wait_physics_frames(2)
	for snapshot: int in _client_motion.settings.seed_samples:
		_take_in_snapshot(LATE_BEFORE_STEP)
	var now: float = NetManager.local_time()
	NetManager.clock.add_answer(now, now + CLOCK_STEP, now)
	_take_in_snapshot(LATE_AFTER_STEP)
	await wait_physics_frames(2)
	var settings: RemoteViewSettings = _client_motion.settings
	var added: float = 1.0 / settings.send_rate_hz + settings.view_margin_seconds
	assert_gt(LATE_AFTER_STEP, LATE_BEFORE_STEP + CLOCK_STEP, "so the last one sets the aim")
	assert_almost_eq(_client_motion.view_delay.target(), LATE_AFTER_STEP + added, 0.005)


## The client copy takes in a snapshot, of no movers, sent `lateness` ago.
func _take_in_snapshot(lateness: float) -> void:
	var none: PackedFloat32Array = PackedFloat32Array()
	_client_motion._apply_motion(
		NetManager.session_time() - lateness, PackedInt64Array(), PackedVector3Array(), none, none
	)
