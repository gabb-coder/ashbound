extends Node
## One peer of the multi-process movement check. Run it through sync_smoke.sh.
##
## Each peer loads the sandbox with a player spawner. A peer started with
## --walk and --join-delay first walks forward for a while offline, then
## joins, then walks again, so that spawning on join, live movement and
## staying put on leaving are all exercised.
##
## User arguments (after `--`): --host or --join, --label=NAME, --port=N,
## --lifetime=SECONDS, --walk, --join-delay=SECONDS.

const TICK_SECONDS: float = 0.5
const DEFAULT_LIFETIME_SECONDS: float = 5.0
const WALK_SECONDS: float = 1.0
const WALK_AGAIN_AFTER_SECONDS: float = 1.5

var _label: String = "peer"
var _port: int = 0

@onready var _spawner: PlayerSpawner = $Players


func _ready() -> void:
	var options: Dictionary[String, String] = _parse_options(OS.get_cmdline_user_args())
	_label = options.get("label", _label)
	_port = int(options.get("port", str(NetManager.default_port)))
	var lifetime: float = float(options.get("lifetime", str(DEFAULT_LIFETIME_SECONDS)))
	var join_delay: float = float(options.get("join-delay", "0"))

	EventBus.session_started.connect(_on_session_started.bind(options.has("walk")))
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


func _join() -> void:
	_log("joining")
	_check(NetManager.join_game(NetManager.default_address, _port))


func _check(error: Error) -> void:
	if error != OK:
		_log("start_failed:%s" % error_string(error))
		get_tree().quit(1)


func _on_session_started(walks: bool) -> void:
	_log("session_started")
	if walks and not NetManager.is_host():
		_start_timer(WALK_AGAIN_AFTER_SECONDS, true, _walk_for.bind(WALK_SECONDS))


func _walk_for(seconds: float) -> void:
	Input.action_press(&"move_forward")
	_start_timer(seconds, true, Input.action_release.bind(&"move_forward"))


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
	get_tree().quit()


## Logs every player this peer has: `x<peer id>` and `z<peer id>` are that
## player's canonical position, and `locals` counts the players this peer
## controls.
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
	print("SMOKE label=%s event=%s id=%d count=%d locals=%d%s end" % [
		_label, event, NetManager.local_peer_id(), _spawner.player_count(), locals, positions,
	])


func _parse_options(arguments: PackedStringArray) -> Dictionary[String, String]:
	var options: Dictionary[String, String] = {}
	for argument: String in arguments:
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	return options
