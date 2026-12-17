extends Node
## One peer of the multi-process movement and shot checks. Run it through
## sync_smoke.sh or shots_smoke.sh.
##
## Each peer loads the sandbox with a player spawner. A peer started with
## --walk and --join-delay first walks forward for a while offline, then
## joins, then walks again, so that spawning on join, live movement and
## staying put on leaving are all exercised.
##
## A peer started with --fire-after holds the trigger for a moment at each of
## the given times after its session starts. Every peer counts the rounds it
## flies and the ones that strike something, its own and other players'.
##
## Every peer also counts the noises it hears (EventBus.noise_made): its own
## and other players' footfalls and shots, others' kit shifting, and rounds
## striking the world.
##
## A peer started with --crouch-after holds crouch from that many seconds
## after its session starts, for --crouch-for seconds.
##
## --lag, --jitter (milliseconds) and --loss (percent) put a stand-in for a
## poor connection on what this peer receives about other players.
##
## User arguments (after `--`): --host or --join, --label=NAME, --port=N,
## --lifetime=SECONDS, --walk, --join-delay=SECONDS,
## --fire-after=SECONDS[,SECONDS...], --crouch-after=SECONDS,
## --crouch-for=SECONDS, --lag=MS, --jitter=MS, --loss=PERCENT.

const TICK_SECONDS: float = 0.5
const DEFAULT_LIFETIME_SECONDS: float = 5.0
const WALK_SECONDS: float = 1.0
const WALK_AGAIN_AFTER_SECONDS: float = 1.5
const FIRE_SECONDS: float = 0.5
const DEFAULT_CROUCH_SECONDS: float = 2.0
const MILLISECONDS_PER_SECOND: float = 1000.0
const PERCENT: float = 100.0
## Noises counted, by the start of their sound's id.
const NOISE_KINDS: Dictionary[String, String] = {
	"footstep_": "steps", "rifle_fire": "fire", "gear_": "gear", "impact_": "struck",
}

var _label: String = "peer"
var _port: int = 0
var _shots: int = 0
var _impacts: int = 0
## Noises heard so far: "<kind>_<mine, theirs or world>" to how many.
var _noises: Dictionary[String, int] = {}
## Seconds after the session starts at which to fire a burst.
var _fire_times: PackedFloat64Array = []
## Seconds after the session starts at which to crouch; negative for never.
var _crouch_after: float = -1.0
var _crouch_seconds: float = DEFAULT_CROUCH_SECONDS

@onready var _spawner: PlayerSpawner = $Players


func _ready() -> void:
	var options: Dictionary[String, String] = _parse_options(OS.get_cmdline_user_args())
	_label = options.get("label", _label)
	_port = int(options.get("port", str(NetManager.default_port)))
	var lifetime: float = float(options.get("lifetime", str(DEFAULT_LIFETIME_SECONDS)))
	var join_delay: float = float(options.get("join-delay", "0"))

	Combat.rounds.round_launched.connect(_on_round_launched)
	Combat.rounds.round_landed.connect(_on_round_landed)
	EventBus.noise_made.connect(_on_noise_made)
	EventBus.session_started.connect(_on_session_started.bind(options.has("walk")))
	_fire_times = options.get("fire-after", "").split_floats(",", false)
	_crouch_after = float(options.get("crouch-after", "-1"))
	_crouch_seconds = float(options.get("crouch-for", str(DEFAULT_CROUCH_SECONDS)))
	_degrade_link(options)
	EventBus.session_ended.connect(func(reason: StringName) -> void: _log("ended:%s" % reason))
	_start_timer(TICK_SECONDS, false, _log.bind("tick"))
	_start_timer(lifetime, true, _on_lifetime_elapsed)

	if options.has("host"):
		_check(NetManager.host_game(_port))
	elif join_delay > 0.0:
		_walk_for(WALK_SECONDS)
		_start_timer(join_delay, true, _join)
	else:
		_join()


## Makes what this peer receives about other players late, uneven or lossy.
func _degrade_link(options: Dictionary[String, String]) -> void:
	if not (options.has("lag") or options.has("jitter") or options.has("loss")):
		return
	var link: LinkConditioner = LinkConditioner.new(_label.hash())
	link.delay = float(options.get("lag", "0")) / MILLISECONDS_PER_SECOND
	link.jitter = float(options.get("jitter", "0")) / MILLISECONDS_PER_SECOND
	link.loss = float(options.get("loss", "0")) / PERCENT
	_spawner.get_state_sync().link = link


func _join() -> void:
	_log("joining")
	_check(NetManager.join_game(NetManager.default_address, _port))


func _check(error: Error) -> void:
	if error != OK:
		_log("start_failed:%s" % error_string(error))
		get_tree().quit(1)


func _on_session_started(walks: bool) -> void:
	_log("session_started")
	for seconds: float in _fire_times:
		_start_timer(seconds, true, _fire_burst)
	if walks and not NetManager.is_host():
		_start_timer(WALK_AGAIN_AFTER_SECONDS, true, _walk_for.bind(WALK_SECONDS))
	if _crouch_after >= 0.0:
		_start_timer(_crouch_after, true, _crouch_for.bind(_crouch_seconds))


func _walk_for(seconds: float) -> void:
	Input.action_press(&"move_forward")
	_start_timer(seconds, true, Input.action_release.bind(&"move_forward"))


func _crouch_for(seconds: float) -> void:
	Input.action_press(&"crouch")
	_start_timer(seconds, true, Input.action_release.bind(&"crouch"))


func _fire_burst() -> void:
	Input.action_press(&"fire")
	await get_tree().create_timer(FIRE_SECONDS).timeout
	Input.action_release(&"fire")
	_log("burst_done")


func _on_round_launched(_shot: Shot, _owned: bool) -> void:
	_shots += 1


func _on_round_landed(
	_shot: Shot, _hit: HitscanResult, _velocity: Vector3, _owned: bool
) -> void:
	_impacts += 1


func _on_noise_made(sound: SoundSet, _at: Vector3, _loudness: float, maker: int) -> void:
	var whose: String = "world"
	if maker == NetManager.local_player_id():
		whose = "mine"
	elif maker != 0:
		whose = "theirs"
	for start: String in NOISE_KINDS:
		if String(sound.id).begins_with(start):
			var key: String = "%s_%s" % [NOISE_KINDS[start], whose]
			_noises[key] = _noises.get(key, 0) + 1


func _start_timer(seconds: float, one_shot: bool, callback: Callable) -> void:
	var timer: Timer = Timer.new()
	timer.wait_time = seconds
	timer.one_shot = one_shot
	timer.timeout.connect(callback)
	add_child(timer)
	timer.start()


func _on_lifetime_elapsed() -> void:
	_log("closing")
	NetManager.leave_game()
	# Stay a moment as a solo player again so the log shows that state too.
	_start_timer(TICK_SECONDS, true, _quit)


func _quit() -> void:
	_log("solo_again")
	SmokeExit.quit(get_tree())


## Logs every player this peer has: `x<peer id>` and `z<peer id>` are that
## player's canonical position, `s<peer id>` its stance and `e<peer id>` its
## eye height above its feet, and `locals` counts the players this peer
## controls. `shots` and `impacts` count the rounds flown and landed so far.
## The rest count noises heard: `steps_mine` and `steps_theirs` footfalls,
## `fire_mine` and `fire_theirs` shots, `gear_theirs` other players' kit
## shifting, and `struck` rounds striking the world.
func _log(event: String) -> void:
	var positions: String = ""
	var locals: int = 0
	for child: Node in _spawner.get_children():
		var player: Player = child as Player
		if player == null:
			continue
		locals += 1 if player.is_local() else 0
		var world_position: Vector3 = player.get_world_position()
		positions += " x%s=%.2f z%s=%.2f" % [
			player.name, world_position.x, player.name, world_position.z,
		]
		positions += " s%s=%d e%s=%.2f" % [
			player.name, player.get_movement_state().stance,
			player.name, player.get_eye_position().y - player.global_position.y,
		]
	var noises: String = ""
	for key: String in ["steps_mine", "steps_theirs", "fire_mine", "fire_theirs", "gear_theirs"]:
		noises += " %s=%d" % [key, _noises.get(key, 0)]
	noises += " struck=%d" % _noises.get("struck_world", 0)
	print("SMOKE label=%s event=%s id=%d count=%d locals=%d shots=%d impacts=%d%s%s end" % [
		_label, event, NetManager.local_peer_id(), _spawner.player_count(), locals,
		_shots, _impacts, noises, positions,
	])


func _parse_options(arguments: PackedStringArray) -> Dictionary[String, String]:
	var options: Dictionary[String, String] = {}
	for argument: String in arguments:
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	return options
