extends Node
## One peer of the multi-process lag compensation check. Run it through
## lagcomp_smoke.sh.
##
## The scene holds a player spawner, a RailMover sliding to and fro across
## the line of fire 12 m out, and a block off to one side. The host shoots
## the rail where it stands. A client sees the rail only through snapshots,
## drawn a moment in the past, and shoots it where it sees it: to judge those
## claims the host has to rewind the rail to where the client saw it. A
## client can also send claims straight over the RPC, the way a tampered
## client could: rounds aimed a metre above the drawn head, then rounds
## stamped too long ago for the host to rewind that far. The host logs every
## claim as it judges it (claim_log.gd).
##
## --lag, --jitter (milliseconds) and --loss (percent) put a stand-in for a
## poor connection on everything this peer receives (NetManager.links).
##
## User arguments (after `--`): --host or --join, --label=NAME, --port=N,
## --lifetime=SECONDS, --host-shots-at=SECONDS, --honest=FROM,EVERY,COUNT,
## --cheat-at=SECONDS, --lag=MS, --jitter=MS, --loss=PERCENT. Times are in
## seconds after this peer started.

const ClaimLog: GDScript = preload("res://tests/manual/claim_log.gd")
const TICK_SECONDS: float = 0.5
const DEFAULT_LIFETIME_SECONDS: float = 5.0
const HEAD: StringName = &"head"
const BODY: StringName = &"body"
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
## The host's own rounds, and the time between them, s: more than the
## rifle's 0.1 s a shot, so the claim rate limit lets every one through.
const HOST_SHOTS: int = 6
const HOST_SHOT_SPACING: float = 0.15
## Claims aimed this far above the drawn head, m; how many; and the time
## between them, s, again inside the claim rate limit.
const HIGH_ABOVE: float = 1.0
const HIGH_CLAIMS: int = 10
const HIGH_CLAIM_SPACING: float = 0.12
## Honest-aim claims stamped this long ago, s, and how many. With the rifle's
## 0.63 s of flight even a round's last step is then further back than the
## host's 1 s rewind bound, whatever pose age the client reported.
const STALE_AGE: float = 2.0
const STALE_CLAIMS: int = 3
const MILLISECONDS_PER_SECOND: float = 1000.0
const PERCENT: float = 100.0

var _label: String = "peer"
var _started_at: float = 0.0
## What to do and when: [seconds after this peer started, Callable],
## earliest first. Run from _physics_process, where players fire.
var _due: Array[Array] = []
## Logs the host's judgement of every claim.
var _claims: RefCounted

@onready var _spawner: PlayerSpawner = $Players
@onready var _rail: RailMover = $RailMover
@onready var _target: Damageable = $RailMover/Damageable


func _ready() -> void:
	_started_at = NetManager.local_time()
	var options: Dictionary[String, String] = _parse_options(OS.get_cmdline_user_args())
	_label = options.get("label", _label)
	var port: int = int(options.get("port", str(NetManager.default_port)))
	var lifetime: float = float(options.get("lifetime", str(DEFAULT_LIFETIME_SECONDS)))
	_claims = ClaimLog.new(_log, RIFLE)
	_degrade_link(options)
	Combat.rounds.round_landed.connect(_on_round_landed)
	EventBus.session_started.connect(_log.bind("session_started", ""))
	EventBus.session_ended.connect(_on_session_ended)
	_schedule(options)

	var error: Error = OK
	if options.has("host"):
		error = NetManager.host_game(port)
	else:
		error = NetManager.join_game(NetManager.default_address, port)
	if error != OK:
		_log("start_failed", error_string(error))
		get_tree().quit(1)
		return
	_start_timer(TICK_SECONDS, false, _on_tick)
	_start_timer(lifetime, true, _on_lifetime_elapsed)


func _physics_process(_delta: float) -> void:
	var elapsed: float = NetManager.local_time() - _started_at
	while not _due.is_empty() and _due[0][0] <= elapsed:
		var action: Callable = _due.pop_front()[1]
		action.call()


## Makes what this peer receives late, uneven or lossy.
func _degrade_link(options: Dictionary[String, String]) -> void:
	if not (options.has("lag") or options.has("jitter") or options.has("loss")):
		return
	NetManager.links.configure(
		float(options.get("lag", "0")) / MILLISECONDS_PER_SECOND,
		float(options.get("jitter", "0")) / MILLISECONDS_PER_SECOND,
		float(options.get("loss", "0")) / PERCENT,
		_label.hash(),
	)


func _schedule(options: Dictionary[String, String]) -> void:
	if options.has("host-shots-at"):
		for index: int in HOST_SHOTS:
			var at: float = float(options["host-shots-at"]) + index * HOST_SHOT_SPACING
			_due.append([at, _fire_at_rail.bind(_zone(index))])
	var honest: PackedFloat64Array = options.get("honest", "").split_floats(",", false)
	if honest.size() == 3:
		for index: int in int(honest[2]):
			_due.append([honest[0] + index * honest[1], _fire_at_rail.bind(_zone(index))])
	if options.has("cheat-at"):
		var first: float = float(options["cheat-at"])
		for index: int in HIGH_CLAIMS:
			_due.append([first + index * HIGH_CLAIM_SPACING, _claim_high])
		for index: int in STALE_CLAIMS:
			_due.append([first + HIGH_CLAIMS * HIGH_CLAIM_SPACING, _claim_stale.bind(_zone(index))])
	_due.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func _zone(index: int) -> StringName:
	return HEAD if index % 2 == 0 else BODY


## Fires a real round from this peer's eye at the rail's `zone` where this
## peer draws it now. Combat claims every one that strikes.
func _fire_at_rail(zone: StringName) -> void:
	var player: Player = _spawner.get_local_player()
	if player == null or not NetManager.is_online() or not _rail.visible:
		_log("skipped", "zone=%s" % zone)
		return
	var eye: Vector3 = player.get_eye_position()
	var aim: Vector3 = eye.direction_to(_target.get_hitboxes(zone)[0].global_position)
	var shot: Shot = Shot.create(
		WorldOrigin.to_world(eye), aim, NetManager.session_time(), RIFLE, NetManager.local_peer_id()
	)
	Combat.rounds.launch(shot, [player.get_rid()], true)
	_log("fired", "zone=%s" % zone)


func _claim_high() -> void:
	var head: Vector3 = _target.get_hitboxes(HEAD)[0].global_position
	_send_raw(HEAD, head + Vector3.UP * HIGH_ABOVE, NetManager.session_time(), "cheat_high")


func _claim_stale(zone: StringName) -> void:
	var aim: Vector3 = _target.get_hitboxes(zone)[0].global_position
	_send_raw(zone, aim, NetManager.session_time() - STALE_AGE, "cheat_stale")


## Claims straight over the RPC that a round from this peer's eye towards
## `aim` (local), fired at `fire_time`, struck the rail's `zone`.
func _send_raw(zone: StringName, aim: Vector3, fire_time: float, event: String) -> void:
	var player: Player = _spawner.get_local_player()
	if player == null or not NetManager.is_connected_to_host():
		_log("skipped", "zone=%s" % zone)
		return
	var eye: Vector3 = player.get_eye_position()
	Combat._submit_hit_claim.rpc_id(
		NetManager.HOST_PEER_ID, _target.target_id, zone, WorldOrigin.to_world(eye),
		eye.direction_to(aim), fire_time, RIFLE.id,
	)
	_log(event, "zone=%s" % zone)


## Every landing of this peer's own rounds on the rail, which Combat claims.
func _on_round_landed(_shot: Shot, hit: HitscanResult, _velocity: Vector3, owned: bool) -> void:
	var hitbox: Hitbox = hit.collider as Hitbox
	if owned and hitbox != null:
		_log("claimed", "zone=%s" % hitbox.zone)


func _start_timer(seconds: float, one_shot: bool, callback: Callable) -> void:
	var timer: Timer = Timer.new()
	timer.wait_time = seconds
	timer.one_shot = one_shot
	timer.timeout.connect(callback)
	add_child(timer)
	timer.start()


## `delay` is a client's view delay and `aim` what it is moving toward;
## `pose_age` is what it reports to the host, the delay plus one physics
## tick, once the delay is seeded.
func _on_tick() -> void:
	if not NetManager.is_online():
		return
	var delay: ViewDelay = Combat.motion.view_delay
	var pose_age: String = "-"
	if not NetManager.is_host() and delay.is_seeded():
		pose_age = "%.3f" % (delay.current() + 1.0 / Engine.physics_ticks_per_second)
	_log("tick", "clock=%s rail=%s delay=%.3f aim=%.3f pose_age=%s" % [
		"host" if NetManager.is_host() else str(NetManager.clock.is_synced()),
		"shown" if _rail.visible else "hidden", delay.current(), delay.target(), pose_age,
	])


func _on_lifetime_elapsed() -> void:
	_log("closing")
	NetManager.leave_game()
	SmokeExit.quit(get_tree())


func _on_session_ended(reason: StringName) -> void:
	_log("session_ended", "reason=%s" % reason)
	if reason != NetManager.END_LEFT:
		SmokeExit.quit(get_tree())


func _log(event: String, details: String = "") -> void:
	print("SMOKE label=%s event=%s id=%d health=%d %s end" % [
		_label, event, NetManager.local_peer_id(), roundi(_target.health), details,
	])


func _parse_options(arguments: PackedStringArray) -> Dictionary[String, String]:
	var options: Dictionary[String, String] = {}
	for argument: String in arguments:
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	return options
