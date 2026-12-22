extends Node
## One peer of the multi-process monster check. Run it through
## monsters_smoke.sh.
##
## The scene is the sandbox with a player spawner and a MonsterPacks with one
## den, SmokeDen, behind the Wall: two Ashmaws, out of sight of the spawn
## slots. A peer started with --threat-at fires a rifle round from its eye
## into the ground at THREAT_POINT (or --threat-point=X,Z), a real round
## every peer flies and hears land: a threat noise the pack comes to look
## into. With --threat-rounds=N it fires N, THREAT_SPACING apart, close
## enough to be heard as one: a shot reaches the other peers unreliably, so
## on a lossy link a single one may never reach the host.
##
## Peers move as smoke_mover.gd has them: one started with --strafe-from
## walks left and right across its slot from then on; one with --walk-from
## walks straight forward or back from then until it stands at canonical z
## --walk-to; one with --crouch-at crouches then, and with --stand-at stands
## up. A peer started with --shoot-from shoots monsters' throats while they
## wind up, from then on (throat_shooter.gd, with --shoot-every and
## --shoot-hold). Every peer logs every monster it has, every state it enters
## and every player's health (monster_log.gd); the host also logs the pack's
## tokens and windups, spacing, the minds' cost, every claim it judges
## (claim_log.gd), and what its AI forgets as a player leaves
## (EnemySync.debug).
##
## --stress-monsters=N (host) spawns N monsters instead: DEN_SIZE to a den,
## at SmokeDen and further dens of its own, for the cost of N minds.
## --lag, --jitter (milliseconds) and --loss (percent) put a stand-in for a
## poor connection on everything this peer receives (NetManager.links).
##
## User arguments (after `--`): --host or --join, --label=NAME, --port=N,
## --start=SECONDS, --leave-at=SECONDS, --threat-at=SECONDS,
## --threat-point=X,Z, --threat-rounds=N, --strafe-from=SECONDS,
## --walk-from=SECONDS, --walk-to=Z, --crouch-at=SECONDS, --stand-at=SECONDS,
## --shoot-from=SECONDS, --shoot-every=N, --shoot-hold=SECONDS,
## --stress-monsters=N, --lag=MS, --jitter=MS, --loss=PERCENT. Times are
## seconds since the host was started, the shell's timeline: this peer
## counts from --start, the moment the shell started it.

const ClaimLog: GDScript = preload("res://tests/manual/claim_log.gd")
const MonsterLog: GDScript = preload("res://tests/manual/monster_log.gd")
const ThroatShooter: GDScript = preload("res://tests/manual/throat_shooter.gd")
const SmokeMover: GDScript = preload("res://tests/manual/smoke_mover.gd")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
## Where a threat round is aimed unless told, canonical m: the ground 4 m on
## this side of the Wall, in front of the second spawn slot.
const THREAT_POINT: Vector3 = Vector3(2.0, 0.0, -20.0)
## Time between threat rounds, s: the rifle's cycle, within the hearing's
## coalesce_seconds, so the pack takes them for one noise.
const THREAT_SPACING: float = 0.1
## Monsters to a den under --stress-monsters, and where the dens after
## SmokeDen stand, canonical m: in the open round the arena, apart enough
## that their packs start clear of one another.
const DEN_SIZE: int = 4
const STRESS_DENS: Array[Vector3] = [
	Vector3(-30.0, 0.0, -40.0), Vector3(30.0, 0.0, -40.0), Vector3(-40.0, 0.0, -12.0),
	Vector3(40.0, 0.0, -12.0), Vector3(0.0, 0.0, -60.0), Vector3(-20.0, 0.0, -70.0),
	Vector3(20.0, 0.0, -70.0), Vector3(-45.0, 0.0, -45.0), Vector3(45.0, 0.0, -45.0),
]
const MILLISECONDS_PER_SECOND: float = 1000.0
const PERCENT: float = 100.0

var _label: String = "peer"
## When the shell started this peer, s on its timeline.
var _start: float = 0.0
var _started_at: float = 0.0
## What this peer does and when: [seconds on the timeline, Callable],
## earliest first. Run from _physics_process, where players move and fire.
var _due: Array[Array] = []
var _leaving: bool = false
## Where this peer's threat rounds go, canonical m.
var _threat_point: Vector3 = THREAT_POINT
var _monster_log: RefCounted
var _shooter: RefCounted
var _mover: RefCounted
## Logs the host's judgement of every claim.
var _claims: RefCounted

@onready var _spawner: PlayerSpawner = $Players
@onready var _packs: MonsterPacks = $MonsterPacks


func _ready() -> void:
	_started_at = NetManager.local_time()
	var options: Dictionary[String, String] = _parse_options(OS.get_cmdline_user_args())
	_label = options.get("label", _label)
	_start = float(options.get("start", "0"))
	_claims = ClaimLog.new(_log, RIFLE)
	_degrade_link(options)
	_monster_log = MonsterLog.new(_log, _packs)
	_shooter = ThroatShooter.new(_log, _spawner)
	_shooter.every = maxi(int(options.get("shoot-every", "1")), 1)
	_shooter.hold = float(options.get("shoot-hold", "0"))
	_mover = SmokeMover.new(_log, _spawner)
	if options.has("stress-monsters"):
		_add_stress_dens(int(options["stress-monsters"]))
	EventBus.session_started.connect(_log.bind("session_started", ""))
	EventBus.session_ended.connect(_on_session_ended)
	EventBus.player_left.connect(func(peer: int) -> void: _log("left", "peer=%d" % peer))
	_schedule(options)

	var port: int = int(options.get("port", str(NetManager.default_port)))
	var error: Error = OK
	if options.has("host"):
		EnemySync.debug = true
		error = NetManager.host_game(port)
	else:
		error = NetManager.join_game(NetManager.default_address, port)
	if error != OK:
		_log("start_failed", error_string(error))
		get_tree().quit(1)
		return


func _physics_process(delta: float) -> void:
	while not _due.is_empty() and _due[0][0] <= _now():
		var action: Callable = _due.pop_front()[1]
		action.call()
	if not _leaving:
		_mover.step(_now())
		_shooter.step()
		_monster_log.step(delta)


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
	if options.has("threat-point"):
		var at: PackedStringArray = options["threat-point"].split(",")
		_threat_point = Vector3(float(at[0]), 0.0, float(at[1]))
	if options.has("threat-at"):
		for index: int in maxi(int(options.get("threat-rounds", "1")), 1):
			_due.append([float(options["threat-at"]) + index * THREAT_SPACING, _fire_threat])
	if options.has("shoot-from"):
		_due.append([float(options["shoot-from"]), func() -> void: _shooter.on = true])
	if options.has("strafe-from"):
		_mover.strafe(float(options["strafe-from"]))
	if options.has("walk-from"):
		_mover.walk(float(options["walk-from"]), float(options.get("walk-to", "0")))
	if options.has("crouch-at"):
		_due.append([float(options["crouch-at"]), _mover.crouch.bind(true)])
	if options.has("stand-at"):
		_due.append([float(options["stand-at"]), _mover.crouch.bind(false)])
	if options.has("leave-at"):
		_due.append([float(options["leave-at"]), _leave])
	_due.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


## Dens enough for `count` monsters, DEN_SIZE to each: SmokeDen and as many
## of STRESS_DENS as it takes. Their names sort after SmokeDen's, so it keeps
## den index 0.
func _add_stress_dens(count: int) -> void:
	var dens: int = mini(ceili(float(count) / DEN_SIZE), STRESS_DENS.size() + 1)
	_packs.pack_size_override = DEN_SIZE
	for index: int in dens - 1:
		var den: Marker3D = Marker3D.new()
		den.name = "SmokeDenStress%d" % index
		den.position = STRESS_DENS[index]
		den.add_to_group(_packs.den_group)
		add_child(den)
	_log("stress", "dens=%d per_den=%d" % [dens, DEN_SIZE])


## One real rifle round from this peer's eye into the ground at
## _threat_point (ThroatShooter.fire): every peer flies it, and the host's
## monsters hear it leave and land.
func _fire_threat() -> void:
	var player: Player = _spawner.get_local_player()
	if player == null or not NetManager.is_online():
		_log("skipped", "what=threat")
		return
	ThroatShooter.fire(player, WorldOrigin.to_local(_threat_point))
	_log("threat_fired", "x=%.2f z=%.2f" % [_threat_point.x, _threat_point.z])


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	_mover.stop()
	_monster_log.log_total()
	_log("leaving", "")
	NetManager.leave_game()
	SmokeExit.quit(get_tree())


func _on_session_ended(reason: StringName) -> void:
	_log("session_ended", "reason=%s" % reason)
	if reason != NetManager.END_LEFT and not _leaving:
		_leaving = true
		SmokeExit.quit(get_tree())


func _log(event: String, details: String = "") -> void:
	print("SMOKE label=%s event=%s id=%d t=%.3f s=%.4f %s end" % [
		_label, event, NetManager.local_peer_id(), _now(), NetManager.session_time(), details,
	])


func _parse_options(arguments: PackedStringArray) -> Dictionary[String, String]:
	var options: Dictionary[String, String] = {}
	for argument: String in arguments:
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	return options
