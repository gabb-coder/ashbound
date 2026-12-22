class_name LagCompensation
extends Node
## Where things were a moment ago, so the host can judge a hit claim where
## the shooter saw the target (/root/Combat/LagCompensation, authority 1).
##
## Combat's first child, so it runs before Rounds and before scene nodes in
## every physics tick. On every peer it stamps the tick on the session clock
## (TickClock). On the host it then records every registered mover's hitbox
## centres (canonical) and radii at that stamp: the poses set last tick, which
## are what queries meet this tick. The host also keeps each player's
## reported trail and each client's reported pose age, the age of the poses
## its rounds meet.
##
## The host role is this node's own MultiplayerAPI being the server, which
## for /root/Combat is exactly NetManager.is_host(); it also lets a test run
## a client copy under a MultiplayerAPI of its own.

## The session clock moving by more than this between ticks is a step (a
## client syncing or leaving): the tick stamps start again from it, s.
const CLOCK_STEP_SECONDS: float = 0.002
## Player state arrives this many times a second (PlayerStateSync), Hz.
const PLAYER_STATES_PER_SECOND: float = 20.0

var settings: LagCompensationSettings = preload("res://src/net/default_lag_compensation.tres")
## Host only: where each player reported standing, keyed by their sent_at.
var trails: PlayerTrails

var _clock: TickClock
var _movers: Dictionary[int, ReplicatedMotion] = {}
var _histories: Dictionary[int, PositionHistory] = {}
## Host only: per peer, when each pose-age report was made (the client's
## session clock) and the age it reported, oldest first, s.
var _report_times: Dictionary[int, PackedFloat64Array] = {}
var _report_ages: Dictionary[int, PackedFloat64Array] = {}
var _clock_offset: float = NAN


func _ready() -> void:
	_clock = TickClock.new(Engine.physics_ticks_per_second, settings.stamp_reanchor_seconds)
	var trail_capacity: int = settings.trail_capacity(PLAYER_STATES_PER_SECOND)
	trails = PlayerTrails.new(trail_capacity, settings.trail_restart_seconds)


func _physics_process(_delta: float) -> void:
	_follow_clock_steps()
	var stamp: float = _clock.advance(NetManager.session_time())
	if multiplayer.is_server():
		_record_movers(stamp)


## This tick's stamp, s on the session clock. Every peer has one.
func stamp() -> float:
	return _clock.current()


## When what the host poses or starts this tick becomes visible to queries,
## history and snapshots: the next tick's stamp, estimated, s.
func pose_stamp() -> float:
	return stamp() + 1.0 / Engine.physics_ticks_per_second


func register_mover(motion: ReplicatedMotion) -> void:
	_movers[motion.mover_id()] = motion


func unregister_mover(motion: ReplicatedMotion) -> void:
	var id: int = motion.mover_id()
	if _movers.get(id) == motion:
		_movers.erase(id)
		_histories.erase(id)


## The recorded poses of the mover `target_id`; null if it has none.
func history_of(target_id: int) -> PositionHistory:
	return _histories.get(target_id)


## How old, on `peer_id`'s view, the poses were that a round it fired at
## `at_time` (its session clock) met, s. 0 for this peer's own shots; for a
## client, its newest report made by then, else its oldest, else the least.
func pose_age_for(peer_id: int, at_time: float) -> float:
	if peer_id == NetManager.local_peer_id():
		return 0.0
	var times: PackedFloat64Array = _report_times.get(peer_id, PackedFloat64Array())
	if times.is_empty():
		return settings.min_pose_age
	var ages: PackedFloat64Array = _report_ages[peer_id]
	for index: int in range(times.size() - 1, -1, -1):
		if times[index] <= at_time:
			return ages[index]
	return ages[0]


## Host: `peer_id` reported standing at `feet` (canonical) at `sent_at` (its
## session clock), with a collider `height` in metres.
func record_player(peer_id: int, sent_at: float, feet: Vector3, height: float) -> void:
	trails.record(peer_id, sent_at, feet, height)


## Client: tells the host the age of the poses this peer's rounds meet,
## `seconds`, as of `reported_at` on this peer's session clock.
func report_pose_age(reported_at: float, seconds: float) -> void:
	if multiplayer.get_peers().has(NetManager.HOST_PEER_ID):
		_report_pose_age.rpc_id(NetManager.HOST_PEER_ID, reported_at, seconds)


## Everything HitValidator.judge needs for a claim from `peer_id` that `shot`
## struck `target` (null if unknown) in `zone`.
func context_for(peer_id: int, target: Damageable, zone: StringName, shot: Shot) -> ClaimContext:
	var context: ClaimContext = ClaimContext.new()
	context.peer_id = peer_id
	context.target = target
	context.zone = zone
	context.shot = shot
	context.settings = settings
	context.now = NetManager.session_time()
	context.pose_age = pose_age_for(peer_id, shot.fire_time)
	context.has_shooter = GameState.has_player_position(peer_id)
	context.shooter_position = _shooter_position(peer_id, shot.fire_time)
	if target != null:
		context.history = history_of(target.target_id)
	if context.history != null:
		context.others = _shield_candidates(target.target_id, shot.origin)
	return context


func forget_peer(peer_id: int) -> void:
	trails.forget(peer_id)
	_report_times.erase(peer_id)
	_report_ages.erase(peer_id)


## Forgets every trail, report and history, as when a session ends.
func clear() -> void:
	trails.clear()
	_report_times.clear()
	_report_ages.clear()
	_histories.clear()


## `reported_at` is on the sender's session clock and `seconds` is the age of
## the poses its rounds meet, both s.
@rpc("any_peer", "call_remote", "reliable")
func _report_pose_age(reported_at: float, seconds: float) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	NetManager.links.deliver(sender, _accept_pose_age.bind(sender, reported_at, seconds), true)


## Host: keeps a pose-age report from `sender`, clamped to the settings.
func _accept_pose_age(sender: int, reported_at: float, seconds: float) -> void:
	var local: bool = sender == 0 or sender == NetManager.local_peer_id()
	if not multiplayer.is_server() or local or not is_finite(reported_at) or not is_finite(seconds):
		return
	var times: PackedFloat64Array = _report_times.get(sender, PackedFloat64Array())
	var ages: PackedFloat64Array = _report_ages.get(sender, PackedFloat64Array())
	times.append(reported_at)
	ages.append(clampf(seconds, settings.min_pose_age, settings.max_pose_age))
	while times.size() > settings.pose_age_reports_kept:
		times.remove_at(0)
		ages.remove_at(0)
	_report_times[sender] = times
	_report_ages[sender] = ages


## A client's session clock steps when it syncs or leaves. Stamps only ever
## move on, so after a step back they would crawl; they start again instead,
## and histories stamped on the old clock go.
func _follow_clock_steps() -> void:
	var offset: float = NetManager.clock.to_session(0.0)
	if is_finite(_clock_offset) and absf(offset - _clock_offset) > CLOCK_STEP_SECONDS:
		_clock.reset()
		_histories.clear()
	_clock_offset = offset


func _record_movers(at_stamp: float) -> void:
	for id: int in _movers:
		var damageable: Damageable = _movers[id].damageable
		if not is_instance_valid(damageable):
			continue
		var hitboxes: Array[Hitbox] = damageable.get_all_hitboxes()
		var count: int = hitboxes.size()
		if count == 0 or not hitboxes.all(_is_placed):
			continue
		var history: PositionHistory = _histories.get(id)
		if history == null or history.channels() != count:
			var capacity: int = settings.history_capacity(Engine.physics_ticks_per_second)
			history = PositionHistory.new(count, capacity)
			_histories[id] = history
		var points: PackedVector3Array = PackedVector3Array()
		var radii: PackedFloat32Array = PackedFloat32Array()
		points.resize(count)
		radii.resize(count)
		for channel: int in count:
			points[channel] = WorldOrigin.to_world(hitboxes[channel].global_position)
			radii[channel] = hitboxes[channel].radius
		history.record(at_stamp, points, radii)


func _is_placed(hitbox: Hitbox) -> bool:
	return is_instance_valid(hitbox) and hitbox.is_inside_tree()


## Where `peer_id` stood when it fired at `fire_time`: its trail there when
## the trail covers it (or ends at most trail_lead_allowance before it),
## otherwise where it last reported. Canonical.
func _shooter_position(peer_id: int, fire_time: float) -> Vector3:
	var latest: Vector3 = GameState.get_player_position(peer_id)
	if peer_id == NetManager.local_peer_id() or not is_finite(fire_time):
		return latest
	var sample: Dictionary = trails.sample(peer_id, fire_time)
	var coverage: PositionHistory.Coverage = sample[PlayerTrails.COVERAGE]
	var lead: float = fire_time - trails.newest_time(peer_id)
	var just_past: bool = (
		coverage == PositionHistory.Coverage.AFTER_NEWEST
		and lead <= settings.trail_lead_allowance
	)
	if coverage == PositionHistory.Coverage.INSIDE or just_past:
		return sample[PlayerTrails.FEET]
	return latest


## Histories of other living movers whose root stands within
## shield_search_radius of the line from `origin` (canonical) to the target,
## nearest the shooter first, at most max_shield_candidates. A dead one's
## hitboxes are off on every peer, so rounds pass through it.
func _shield_candidates(target_id: int, origin: Vector3) -> Array[PositionHistory]:
	var others: Array[PositionHistory] = []
	var target_motion: ReplicatedMotion = _movers.get(target_id)
	if target_motion == null:
		return others
	var target_root: Vector3 = target_motion.get_world_position()
	var near: Array[int] = []
	var from_shooter: Dictionary[int, float] = {}
	for id: int in _movers:
		var damageable: Damageable = _movers[id].damageable
		var dead: bool = not is_instance_valid(damageable) or not damageable.is_alive()
		if id == target_id or not _histories.has(id) or dead:
			continue
		var root: Vector3 = _movers[id].get_world_position()
		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(root, origin, target_root)
		if root.distance_to(closest) <= settings.shield_search_radius:
			near.append(id)
			from_shooter[id] = root.distance_to(origin)
	near.sort_custom(func(a: int, b: int) -> bool: return from_shooter[a] < from_shooter[b])
	for id: int in near.slice(0, settings.max_shield_candidates):
		others.append(_histories[id])
	return others
