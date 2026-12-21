extends Node
## One peer of the multi-process combat check. Run it through combat_smoke.sh.
##
## The scene holds a player spawner, a target dummy in the open and another
## behind a wall. A peer started with --shoot sends one honest claim and then
## several dishonest ones straight over the RPC, the way a tampered client
## could. The honest round is stamped just in the past on the session clock
## and one dishonest one just in the future, so the pair only come out right
## if this peer's reading of the host's clock is good to about a tenth of a
## second.
##
## A third dummy is dropped by a host started with --drop-after, and stands
## back up on its own a little later. Every noise a peer hears is logged, so
## the log shows who heard the drones rock, drop and start up again, and a
## late joiner logs what it learnt the third dummy's health was on joining.
##
## --lag, --jitter (milliseconds) and --loss (percent) put a stand-in for a
## poor connection on everything this peer receives (NetManager.links). The
## round stamped in the future is then stamped further ahead, so that it is
## still in the future when it gets through.
##
## User arguments (after `--`): --host or --join, --label=NAME, --port=N,
## --lifetime=SECONDS, --shoot, --drop-after=SECONDS, --lag=MS, --jitter=MS,
## --loss=PERCENT.

const TICK_SECONDS: float = 0.5
const DEFAULT_LIFETIME_SECONDS: float = 5.0
const SHOOT_DELAY_SECONDS: float = 1.0
const HEAD: StringName = &"head"
const BODY: StringName = &"body"
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
## Eye height above where players spawn, and a spot right beside the open
## dummy that the shooter's player is nowhere near.
const CLEAR_ORIGIN: Vector3 = Vector3(0.0, 1.6, 0.0)
const FAKE_ORIGIN: Vector3 = Vector3(0.0, 1.6, -9.0)
const UNKNOWN_TARGET_ID: int = 424242
## How long ago the claimed rounds were fired, s: time enough to fly 10 m.
const SINCE_FIRED: float = 0.05
## How far in the future the impossible round is stamped on a clean link, s.
const AHEAD_CLEAN: float = 0.25
## Resends of one claim the future stamp still covers on a conditioned link:
## the host holds claims in order, so this one can wait behind another's.
const RESENDS_COVERED: float = 3.0
const MILLISECONDS_PER_SECOND: float = 1000.0
const PERCENT: float = 100.0

var _label: String = "peer"
## How far in the future the impossible round is stamped, s: AHEAD_CLEAN,
## plus the link's worst delay and RESENDS_COVERED resends when conditioned.
var _ahead: float = AHEAD_CLEAN

@onready var _damageable: Damageable = $TargetDummy/Damageable
@onready var _hidden: Damageable = $HiddenDummy/Damageable
@onready var _downed: Damageable = $DownedDummy/Damageable


func _ready() -> void:
	var options: Dictionary[String, String] = _parse_options(OS.get_cmdline_user_args())
	_label = options.get("label", _label)
	var port: int = int(options.get("port", str(NetManager.default_port)))
	var lifetime: float = float(options.get("lifetime", str(DEFAULT_LIFETIME_SECONDS)))

	EventBus.session_started.connect(func() -> void: _log("session_started"))
	EventBus.session_ended.connect(_on_session_ended)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	Combat.claim_rejected.connect(_on_claim_rejected)
	_damageable.hit_taken.connect(_on_hit_taken)
	EventBus.noise_made.connect(_on_noise_made)
	_downed.caught_up.connect(_log.bind("caught_up"))
	_degrade_link(options)

	var error: Error = OK
	if options.has("host"):
		error = NetManager.host_game(port)
	else:
		error = NetManager.join_game(NetManager.default_address, port)
	if error != OK:
		_log("start_failed:%s" % error_string(error))
		get_tree().quit(1)
		return

	_start_timer(TICK_SECONDS, false, _on_tick)
	_start_timer(lifetime, true, _on_lifetime_elapsed)
	if options.has("shoot"):
		_start_timer(SHOOT_DELAY_SECONDS, true, _send_claims)
	if options.has("drop-after") and options.has("host"):
		_start_timer(float(options["drop-after"]), true, _drop_dummy)


## Makes what this peer receives late, uneven or lossy, and moves the
## future stamp out of the reach of that lateness.
func _degrade_link(options: Dictionary[String, String]) -> void:
	if not (options.has("lag") or options.has("jitter") or options.has("loss")):
		return
	var lag: float = float(options.get("lag", "0")) / MILLISECONDS_PER_SECOND
	var jitter: float = float(options.get("jitter", "0")) / MILLISECONDS_PER_SECOND
	NetManager.links.configure(
		lag, jitter, float(options.get("loss", "0")) / PERCENT, _label.hash()
	)
	var resend: float = LinkConditioner.RESEND_DELAYS * lag + jitter
	_ahead = AHEAD_CLEAN + lag + jitter + RESENDS_COVERED * resend


## Host only: the third dummy's health runs out on every peer.
func _drop_dummy() -> void:
	Combat._set_target_health.rpc(_downed.target_id, 0.0)
	_log("dropped_dummy")


func _send_claims() -> void:
	var head: Hitbox = _damageable.get_hitboxes(HEAD)[0]
	var fired: float = NetManager.session_time() - SINCE_FIRED
	var honest: Vector3 = CLEAR_ORIGIN.direction_to(head.global_position)
	var shot: Shot = Shot.create(CLEAR_ORIGIN, honest, fired, RIFLE, NetManager.local_peer_id())
	Combat.claim_hit(head, shot)
	_log("sent_honest_claim")

	var target_id: int = _damageable.target_id
	var hidden_head: Vector3 = _hidden.get_hitboxes(HEAD)[0].global_position
	var through_wall: Vector3 = CLEAR_ORIGIN.direction_to(hidden_head)
	var from_elsewhere: Vector3 = FAKE_ORIGIN.direction_to(head.global_position)
	_send_raw(_hidden.target_id, HEAD, CLEAR_ORIGIN, through_wall, fired, RIFLE.id)
	_send_raw(target_id, HEAD, FAKE_ORIGIN, from_elsewhere, fired, RIFLE.id)
	_send_raw(target_id, HEAD, CLEAR_ORIGIN, -honest, fired, RIFLE.id)
	_send_raw(UNKNOWN_TARGET_ID, HEAD, CLEAR_ORIGIN, honest, fired, RIFLE.id)
	_send_raw(target_id, &"tail", CLEAR_ORIGIN, honest, fired, RIFLE.id)
	_send_raw(target_id, HEAD, CLEAR_ORIGIN, honest, fired, &"made_up_cannon")
	_send_raw(target_id, HEAD, CLEAR_ORIGIN, honest, fired + SINCE_FIRED + _ahead, RIFLE.id)
	_log("sent_dishonest_claims")


func _send_raw(
	target_id: int,
	zone: StringName,
	origin: Vector3,
	direction: Vector3,
	fire_time: float,
	weapon_id: StringName,
) -> void:
	Combat._submit_hit_claim.rpc_id(
		NetManager.HOST_PEER_ID, target_id, zone, origin, direction, fire_time, weapon_id
	)


func _start_timer(seconds: float, one_shot: bool, callback: Callable) -> void:
	var timer: Timer = Timer.new()
	timer.wait_time = seconds
	timer.one_shot = one_shot
	timer.timeout.connect(callback)
	add_child(timer)
	timer.start()


func _on_tick() -> void:
	if NetManager.is_online():
		_log("tick")


func _on_lifetime_elapsed() -> void:
	_log("closing")
	NetManager.leave_game()
	SmokeExit.quit(get_tree())


func _on_session_ended(reason: StringName) -> void:
	_log("session_ended:%s" % reason)
	if reason != NetManager.END_LEFT:
		SmokeExit.quit(get_tree())


func _on_damage_dealt(_target_id: int, amount: float, zone: StringName, attacker: int) -> void:
	var mine: bool = attacker == NetManager.local_peer_id()
	_log("damage_dealt:%s:%d:%s" % [zone, roundi(amount), "mine" if mine else "theirs"])


## The hit as the target itself reports it on this peer, which is what its
## figure reacts to. Whether the round came in along -Z (towards the target
## from the shooter's side) is logged with it.
func _on_hit_taken(amount: float, zone: StringName, direction: Vector3) -> void:
	var heading: String = "away" if direction.z < 0.0 else "towards"
	_log("hit_taken:%s:%d:%s" % [zone, roundi(amount), heading])


func _on_noise_made(sound: SoundSet, _at: Vector3, _loudness: float, _maker: int) -> void:
	_log("noise:%s" % sound.id)


func _on_enemy_killed(_enemy_id: int, _killer: int, _position: Vector3) -> void:
	_log("enemy_killed")


func _on_claim_rejected(_peer_id: int, verdict: HitValidator.Verdict) -> void:
	_log("rejected:%s" % HitValidator.Verdict.keys()[verdict])


func _log(event: String) -> void:
	print("SMOKE label=%s event=%s health=%d hidden=%d downed=%d host=%s clock=%s" % [
		_label, event, roundi(_damageable.health), roundi(_hidden.health),
		roundi(_downed.health), NetManager.is_host(),
		"host" if NetManager.is_host() else str(NetManager.clock.is_synced()),
	])


func _parse_options(arguments: PackedStringArray) -> Dictionary[String, String]:
	var options: Dictionary[String, String] = {}
	for argument: String in arguments:
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	return options
