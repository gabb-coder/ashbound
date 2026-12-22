extends Node
## One peer of the multi-process lobby check. Run it through lobby_smoke.sh.
##
## Each peer runs the real main scene and works the lobby menu the way a
## person would: Host or Join at the start, Esc to close the menu, Esc and
## Leave to drop out. Forward is held the whole time, so the log shows the
## player standing still while the menu is open and walking once it closes.
##
## User arguments (after `--`): --host or --join, --label=NAME, --port=N,
## --lifetime=SECONDS, --close-after=SECONDS (after the session starts),
## --leave-after=SECONDS (after the session starts).

const TICK_SECONDS: float = 0.5
const DEFAULT_LIFETIME_SECONDS: float = 5.0
## Grounds that are the same in every run. A guest starts on another one, so it
## has to change to the host's.
const HOST_GROUND_SEED: int = 77
const GUEST_GROUND_SEED: int = 78

var _label: String = "peer"

@onready var _menu: LobbyMenu = $Main/LobbyMenu
@onready var _spawner: PlayerSpawner = $Main/Players


## Before the main scene makes its ground.
func _enter_tree() -> void:
	var is_host: bool = _parse_options(OS.get_cmdline_user_args()).has("host")
	GameState.ground_seed = HOST_GROUND_SEED if is_host else GUEST_GROUND_SEED


func _ready() -> void:
	var options: Dictionary[String, String] = _parse_options(OS.get_cmdline_user_args())
	_label = options.get("label", _label)
	_menu.get_node("%Port").value = int(options.get("port", str(NetManager.default_port)))
	var lifetime: float = float(options.get("lifetime", str(DEFAULT_LIFETIME_SECONDS)))

	EventBus.session_started.connect(_on_session_started.bind(options), CONNECT_ONE_SHOT)
	EventBus.session_ended.connect(func(reason: StringName) -> void: _log("ended:%s" % reason))
	_start_timer(TICK_SECONDS, false, _log.bind("tick"))
	_start_timer(lifetime, true, SmokeExit.quit.bind(get_tree()))

	Input.action_press(&"move_forward")
	_log("start")
	_press("Host" if options.has("host") else "Join")
	_log("pressed")


func _on_session_started(options: Dictionary[String, String]) -> void:
	_log("session_started")
	if options.has("close-after"):
		_start_timer(float(options["close-after"]), true, _press_escape)
	if options.has("leave-after"):
		_start_timer(float(options["leave-after"]), true, _open_menu_and_leave)


func _open_menu_and_leave() -> void:
	if not _menu.is_open():
		_press_escape()
		await get_tree().process_frame
	_press("Leave")
	_log("left")


func _press(button_name: String) -> void:
	var button: Button = _menu.get_node("%" + button_name)
	if button.disabled or not _menu.is_open():
		_log("cannot_press:%s" % button_name)
		return
	button.pressed.emit()


func _press_escape() -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	Input.parse_input_event(event)


func _start_timer(seconds: float, one_shot: bool, callback: Callable) -> void:
	var timer: Timer = Timer.new()
	timer.wait_time = seconds
	timer.one_shot = one_shot
	timer.timeout.connect(callback)
	add_child(timer)
	timer.start()


## `z` is this peer's own canonical Z position; `players` counts the players
## it has spawned.
func _log(event: String) -> void:
	var local_player: Player = _spawner.get_local_player()
	print("SMOKE label=%s event=%s ground=%d open=%s players=%d z=%.2f status=[%s] message=[%s] end" % [
		_label,
		event,
		GameState.ground_seed,
		_menu.is_open(),
		_spawner.player_count(),
		local_player.get_world_position().z if local_player != null else 0.0,
		_menu.get_node("%Status").text,
		_menu.get_node("%Message").text,
	])


func _parse_options(arguments: PackedStringArray) -> Dictionary[String, String]:
	var options: Dictionary[String, String] = {}
	for argument: String in arguments:
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	return options
