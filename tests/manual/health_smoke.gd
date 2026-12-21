extends Node
## One peer of the multi-process player health check. Run it through
## health_smoke.sh.
##
## The scene is the sandbox with a player spawner. At the --damage-at times
## the host hits the second client to join (the "target") for more than its
## full health, which puts it down. A peer started with --medic walks over to
## any teammate who is down during the given windows and holds interact to
## revive them (health_medic.gd); with --leave-after-revives=N it leaves a
## second after the host lets it start its Nth revive. A peer started with
## --walk-away walks forward that long once it has been revived and got up.
## Every peer logs the health events it raises and the player sounds it hears
## (health_log.gd), and the host logs every entry it holds as each peer joins,
## to compare with what the joiner's catch-up gives it.
##
## --fast-timers puts tests/manual/fast_player_health.tres in place of the
## default rules: shorter bleed-out, respawn and revive. --lag, --jitter
## (milliseconds) and --loss (percent) put a stand-in for a poor connection
## on everything this peer receives (NetManager.links).
##
## User arguments (after `--`): --host or --join, --label=NAME, --port=N,
## --start=SECONDS, --leave-at=SECONDS, --damage-at=SECONDS[,SECONDS...],
## --medic=FROM-TO[,FROM-TO...], --leave-after-revives=N,
## --walk-away=SECONDS, --fast-timers, --lag=MS, --jitter=MS, --loss=PERCENT.
## Times are seconds since the host was started, the shell's timeline: this
## peer counts from --start, the moment the shell started it.

const HealthLog: GDScript = preload("res://tests/manual/health_log.gd")
const HealthMedic: GDScript = preload("res://tests/manual/health_medic.gd")
const FAST_SETTINGS: PlayerHealthSettings = preload("res://tests/manual/fast_player_health.tres")
const TICK_SECONDS: float = 0.5
## Each hit, hp: more than full health.
const DAMAGE: float = 100.0
## Where each hit comes from, canonical m: 5 m in front of the first slot.
const DAMAGE_SOURCE: Vector3 = Vector3(0.0, 0.0, -5.0)
const DAMAGE_KIND: StringName = &"smoke"
## The host hits the client that joined at this place in the order, 0 first.
const TARGET_JOIN_ORDER: int = 1
## From being revived to walking away, s: time to get up off the ground.
const WALK_AWAY_AFTER: float = 1.0
## From the host letting the medic start its last revive to leaving, s:
## well inside the revive's time, so the revive is under way when it goes,
## and after the medic has seen (and heard) the target meet the ground.
const LEAVE_AFTER_REVIVE: float = 1.0
const MILLISECONDS_PER_SECOND: float = 1000.0
const PERCENT: float = 100.0

var _label: String = "peer"
## When the shell started this peer, s on its timeline.
var _start: float = 0.0
var _started_at: float = 0.0
## What this peer does and when: [seconds on the timeline, Callable],
## earliest first. Run from _physics_process, where players move.
var _due: Array[Array] = []
## Host only: clients in the order they joined.
var _clients: Array[int] = []
var _leave_after_revives: int = 0
var _revives_started: int = 0
var _walk_away: float = 0.0
var _walked: bool = false
var _leaving: bool = false
var _health_log: HealthLog
var _medic: HealthMedic

@onready var _spawner: PlayerSpawner = $Players


func _ready() -> void:
	_started_at = NetManager.local_time()
	var options: Dictionary[String, String] = _parse_options(OS.get_cmdline_user_args())
	_label = options.get("label", _label)
	_start = float(options.get("start", "0"))
	if options.has("fast-timers"):
		Combat.player_health.settings = FAST_SETTINGS
	_health_log = HealthLog.new(_log, _spawner)
	_degrade_link(options)
	EventBus.session_started.connect(_log.bind("session_started", ""))
	EventBus.session_ended.connect(_on_session_ended)
	EventBus.player_joined.connect(_on_player_joined)
	EventBus.player_left.connect(_on_player_left)
	EventBus.revive_progress_changed.connect(_on_revive_progress_changed)
	EventBus.player_revived.connect(_on_player_revived)
	_schedule(options)

	var port: int = int(options.get("port", str(NetManager.default_port)))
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


func _process(_delta: float) -> void:
	_health_log.step()


func _physics_process(_delta: float) -> void:
	while not _due.is_empty() and _due[0][0] <= _now():
		var action: Callable = _due.pop_front()[1]
		action.call()
	if _medic.is_on_call() and not _leaving:
		_medic.tend(_now())


## Seconds on the shell's timeline, as this peer reckons it.
func _now() -> float:
	return NetManager.local_time() - _started_at + _start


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
	for at: float in options.get("damage-at", "").split_floats(",", false):
		_due.append([at, _hurt_target])
	if options.has("leave-at"):
		_due.append([float(options["leave-at"]), _leave.bind("time")])
	_medic = HealthMedic.new(_spawner, options.get("medic", ""))
	_leave_after_revives = int(options.get("leave-after-revives", "0"))
	_walk_away = float(options.get("walk-away", "0"))
	_due.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func _hurt_target() -> void:
	if not NetManager.is_host() or _clients.size() <= TARGET_JOIN_ORDER:
		_log("skipped")
		return
	var target_id: int = _clients[TARGET_JOIN_ORDER]
	var accepted: bool = Combat.player_health.damage(target_id, DAMAGE, DAMAGE_SOURCE, DAMAGE_KIND)
	_log("damaged", "peer=%d accepted=%s" % [target_id, accepted])


func _walk_for(seconds: float) -> void:
	_log("walking")
	Input.action_press(&"move_forward")
	_start_timer(seconds, true, Input.action_release.bind(&"move_forward"))


func _on_player_joined(peer_id: int) -> void:
	if not NetManager.is_host() or peer_id == NetManager.local_peer_id():
		return
	if not _clients.has(peer_id):
		_clients.append(peer_id)
	_health_log.log_entries(peer_id)


func _on_player_left(peer_id: int) -> void:
	var kept: bool = Combat.player_health.get_vitals(peer_id) != null
	_log("left", "peer=%d entry=%s" % [peer_id, "kept" if kept else "none"])


func _on_revive_progress_changed(
	_target_peer_id: int, reviver_peer_id: int, _started_at: float, _ends_at: float
) -> void:
	if reviver_peer_id == 0 or reviver_peer_id != NetManager.local_player_id():
		return
	_revives_started += 1
	if _revives_started == _leave_after_revives:
		_start_timer(LEAVE_AFTER_REVIVE, true, _leave.bind("revive"))


func _on_player_revived(peer_id: int) -> void:
	if _walk_away > 0.0 and not _walked and peer_id == NetManager.local_player_id():
		_walked = true
		_start_timer(WALK_AWAY_AFTER, true, _walk_for.bind(_walk_away))


func _leave(reason: String) -> void:
	if _leaving:
		return
	_leaving = true
	_medic.stop()
	_log("leaving", "reason=%s" % reason)
	NetManager.leave_game()
	SmokeExit.quit(get_tree())


func _on_session_ended(reason: StringName) -> void:
	_log("session_ended", "reason=%s" % reason)
	if reason != NetManager.END_LEFT:
		SmokeExit.quit(get_tree())


func _start_timer(seconds: float, one_shot: bool, callback: Callable) -> void:
	var timer: Timer = Timer.new()
	timer.wait_time = seconds
	timer.one_shot = one_shot
	timer.timeout.connect(callback)
	add_child(timer)
	timer.start()


## Every player this peer has: `x<peer id>` and `z<peer id>` its canonical
## position, `s<peer id>` its stance (PlayerStance.Kind) and `e<peer id>` its
## eye height above its feet, as this peer draws it.
func _on_tick() -> void:
	var players: String = ""
	for child: Node in _spawner.get_children():
		var player: Player = child as Player
		if player == null:
			continue
		var at: Vector3 = player.get_world_position()
		players += " x%s=%.2f z%s=%.2f s%s=%d e%s=%.2f" % [
			player.name, at.x, player.name, at.z, player.name,
			player.get_movement_state().stance, player.name,
			player.get_eye_position().y - player.global_position.y,
		]
	_log("tick", players.strip_edges())


func _log(event: String, details: String = "") -> void:
	print("SMOKE label=%s event=%s id=%d t=%.3f s=%.3f %s end" % [
		_label, event, NetManager.local_peer_id(), _now(), NetManager.session_time(), details,
	])


func _parse_options(arguments: PackedStringArray) -> Dictionary[String, String]:
	var options: Dictionary[String, String] = {}
	for argument: String in arguments:
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	return options
