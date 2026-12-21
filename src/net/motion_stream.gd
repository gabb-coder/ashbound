class_name MotionStream
extends Node
## Carries host-driven movers to clients (/root/Combat/Motion, authority 1).
##
## Runs right after LagCompensation in every physics tick, before Rounds.
## The host sends every registered mover's canonical root, yaw and aux on
## send ticks, all under this tick's stamp: the same poses LagCompensation
## just recorded. A client draws movers `D_e` in the past (ViewDelay, learnt
## from how late snapshots arrive), poses every replica there before rounds
## fly, and tells the host the age of the poses its rounds meet, D_e plus a
## tick, so the host can rewind to them. Replicas are drawn only once that
## delay is trusted, from the tick the first report goes.
##
## The host role is this node's own MultiplayerAPI being the server, which
## for /root/Combat is exactly NetManager.is_host(); it also lets a test run
## a client copy under a MultiplayerAPI of its own.

## The session clock moving by more than this between ticks is a step (the
## clock syncing): the view delay moves with it, s.
const CLOCK_STEP_SECONDS: float = 0.002

var settings: RemoteViewSettings = preload("res://src/net/default_remote_view.tres")
## Client: how far in the past movers are drawn.
var view_delay: ViewDelay
## Gives the tick stamps and carries the pose-age report. Combat sets its own
## before adding this node; a test running a client copy sets that copy's.
var lag_compensation: LagCompensation

var _movers: Dictionary[int, ReplicatedMotion] = {}
var _clock_offset: float = NAN
## When the last pose-age report went, on this peer's own clock, and what it
## said, s.
var _reported_at: float = -INF
var _reported_age: float = NAN


func _ready() -> void:
	view_delay = ViewDelay.new(settings)
	EventBus.session_started.connect(_restart)


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_send_if_due()
	else:
		_draw_replicas(delta)


func register(motion: ReplicatedMotion) -> void:
	var id: int = motion.mover_id()
	if _movers.has(id) and _movers[id] != motion:
		push_error("Duplicate mover id %d at %s" % [id, motion.get_path()])
		return
	_movers[id] = motion


func unregister(motion: ReplicatedMotion) -> void:
	if _movers.get(motion.mover_id()) == motion:
		_movers.erase(motion.mover_id())


## The host moment rounds meet this tick, s on the session clock: this
## tick's stamp on the host, D_e before it on a client.
func view_time() -> float:
	if multiplayer.is_server():
		return lag_compensation.stamp()
	return lag_compensation.stamp() - view_delay.current()


## The host moment to draw between ticks (in _process), s.
func render_view_time() -> float:
	if multiplayer.is_server():
		return NetManager.session_time()
	return NetManager.session_time() - view_delay.current()


## Nothing is kept per peer yet; here so a departing peer is forgotten
## everywhere Combat forgets it.
func forget_peer(_peer_id: int) -> void:
	pass


## `sent_at` is the host's tick stamp (session clock, s); the arrays hold,
## per mover, its id, canonical root position, yaw (radians) and aux.
@rpc("authority", "call_remote", "unreliable_ordered")
func _receive_motion(
	sent_at: float,
	ids: PackedInt64Array,
	positions: PackedVector3Array,
	yaws: PackedFloat32Array,
	aux: PackedFloat32Array,
) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	var apply: Callable = _apply_motion.bind(sent_at, ids, positions, yaws, aux)
	NetManager.links.deliver(sender, apply, false)


func _apply_motion(
	sent_at: float,
	ids: PackedInt64Array,
	positions: PackedVector3Array,
	yaws: PackedFloat32Array,
	aux: PackedFloat32Array,
) -> void:
	var count: int = ids.size()
	var matched: bool = positions.size() == count and yaws.size() == count and aux.size() == count
	if multiplayer.is_server() or not matched or not is_finite(sent_at):
		return
	# A step since the last tick moves only the readings timed before it.
	_follow_clock_steps()
	if NetManager.clock.is_synced():
		view_delay.note_arrival(sent_at, NetManager.session_time())
	for index: int in count:
		# Snapshots can overtake the spawn of what they move.
		var motion: ReplicatedMotion = _movers.get(ids[index])
		if motion != null:
			motion.push(sent_at, positions[index], yaws[index], aux[index])


func _send_if_due() -> void:
	if _movers.is_empty() or multiplayer.get_peers().is_empty():
		return
	var ticks_per_send: int = maxi(
		roundi(Engine.physics_ticks_per_second / settings.send_rate_hz), 1
	)
	if Engine.get_physics_frames() % ticks_per_send != 0:
		return
	var sent_at: float = lag_compensation.stamp()
	var movers: Array[ReplicatedMotion] = _movers.values()
	var per_packet: int = maxi(settings.movers_per_packet, 1)
	for first: int in range(0, movers.size(), per_packet):
		var ids: PackedInt64Array = PackedInt64Array()
		var positions: PackedVector3Array = PackedVector3Array()
		var yaws: PackedFloat32Array = PackedFloat32Array()
		var aux: PackedFloat32Array = PackedFloat32Array()
		for motion: ReplicatedMotion in movers.slice(first, first + per_packet):
			var state: Array = motion.capture()
			ids.append(motion.mover_id())
			positions.append(state[0])
			yaws.append(state[1])
			aux.append(state[2])
		_receive_motion.rpc(sent_at, ids, positions, yaws, aux)


func _draw_replicas(delta: float) -> void:
	_follow_clock_steps()
	var delay: float = view_delay.step(delta)
	# Drawn only once the host can be told how old the drawn poses are, in
	# this same tick, so it never judges a hit on them at another age.
	var drawable: bool = NetManager.clock.is_synced() and view_delay.is_seeded()
	var view: float = view_time()
	for motion: ReplicatedMotion in _movers.values():
		if drawable:
			motion.pose(view)
		else:
			motion.conceal()
	if drawable:
		_report_pose_age(delay + 1.0 / Engine.physics_ticks_per_second)


## Reports `pose_age` when it has moved by report_min_change and the last
## report is report_min_interval old, and in any case every
## report_max_interval.
func _report_pose_age(pose_age: float) -> void:
	var now: float = NetManager.local_time()
	var since: float = now - _reported_at
	var changed: bool = (
		is_nan(_reported_age) or absf(pose_age - _reported_age) >= settings.report_min_change
	)
	if (changed and since >= settings.report_min_interval) or since >= settings.report_max_interval:
		lag_compensation.report_pose_age(NetManager.session_time(), pose_age)
		_reported_at = now
		_reported_age = pose_age


## A step in the session clock (session time minus this peer's own time) is
## carried into the view delay, so the drawn moment does not jump.
func _follow_clock_steps() -> void:
	var offset: float = NetManager.clock.to_session(0.0)
	if is_finite(_clock_offset) and absf(offset - _clock_offset) > CLOCK_STEP_SECONDS:
		view_delay.note_clock_step(offset - _clock_offset)
	_clock_offset = offset


func _restart() -> void:
	view_delay.reset()
	_reported_at = -INF
	_reported_age = NAN
