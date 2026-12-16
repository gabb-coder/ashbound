extends Node
## One peer of the multi-process network check. Run it through net_smoke.sh,
## which starts a host and several clients and asserts on what each one logs.
##
## User arguments (after `--`): --host or --join, --label=NAME, --port=N,
## --lifetime=SECONDS.

const TICK_SECONDS: float = 0.5
const DEFAULT_LIFETIME_SECONDS: float = 5.0

var _label: String = "peer"


func _ready() -> void:
	var options: Dictionary[String, String] = _parse_options(OS.get_cmdline_user_args())
	_label = options.get("label", _label)
	var port: int = int(options.get("port", str(NetManager.default_port)))
	var lifetime: float = float(options.get("lifetime", str(DEFAULT_LIFETIME_SECONDS)))

	EventBus.player_joined.connect(func(_peer_id: int) -> void: _log("player_joined"))
	EventBus.player_left.connect(func(_peer_id: int) -> void: _log("player_left"))
	EventBus.session_started.connect(func() -> void: _log("session_started"))
	EventBus.session_ended.connect(_on_session_ended)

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
	get_tree().quit()


func _on_tick() -> void:
	if NetManager.is_online():
		_log("tick")


func _on_session_ended(reason: StringName) -> void:
	_log("session_ended:%s" % reason)
	if reason != NetManager.END_LEFT:
		get_tree().quit()


func _log(event: String) -> void:
	print("SMOKE label=%s event=%s count=%d seed=%d host=%s" % [
		_label, event, GameState.player_count(), GameState.world_seed, NetManager.is_host(),
	])


func _parse_options(arguments: PackedStringArray) -> Dictionary[String, String]:
	var options: Dictionary[String, String] = {}
	for argument: String in arguments:
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	return options
