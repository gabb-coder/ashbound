extends Node
## One player's page in the browser co-op check (tests/web/coop_smoke.mjs),
## which starts it with these arguments through tools/web/serve.mjs.
##
## It runs the real main scene and is worked from outside, as a player would
## work it: the page's window.smoke(command, value) presses the menu's
## buttons, types a code, holds keys or fires, and leaves how things stand
## here in window.smokeState as JSON (see _state()). The same JSON goes to
## the console, after "SMOKE ", whenever something in the session happens.
##
## Nothing is drawn: a software renderer would leave no time for anything else.
##
## User arguments (after `--`): --build=ID to pass for another version of the
## game; --lag=MS, --jitter=MS and --loss=PERCENT to put a stand-in for a poor
## connection on everything this page receives (NetManager.links), and
## --label=NAME to seed it with.

const MILLISECONDS_PER_SECOND: float = 1000.0
const PERCENT: float = 100.0
const HEAD: StringName = &"head"
const Shooter: GDScript = preload("res://tests/manual/throat_shooter.gd")

var _window: JavaScriptObject
## Kept here because the browser's side holds no reference of its own.
var _command: JavaScriptObject
var _frames: int = 0
var _ticks: int = 0
## Claims this page, as host, turned down.
var _refused_claims: int = 0
## Messages from other players that got through, when the last one did, and
## the longest wait for one since the last "listen", ms.
var _heard: int = 0
var _heard_at: int = 0
var _longest_silence: int = 0

## Looked up each time: a chapter, or free roam again, puts a new Main there.
var _menu: LobbyMenu:
	get:
		return $Main/LobbyMenu
var _players: PlayerSpawner:
	get:
		return $Main/Players
var _drone: Damageable:
	get:
		return $Main/Sandbox/DummyNear/Damageable


func _ready() -> void:
	var options: Dictionary[String, String] = _parse_options(OS.get_cmdline_user_args())
	get_viewport().disable_3d = true
	if options.has("build"):
		ProjectSettings.set_setting(RoomService.BUILD_SETTING, options["build"])
	NetManager.links.configure(
		float(options.get("lag", "0")) / MILLISECONDS_PER_SECOND,
		float(options.get("jitter", "0")) / MILLISECONDS_PER_SECOND,
		float(options.get("loss", "0")) / PERCENT,
		options.get("label", "").hash(),
	)
	NetManager.links.arrived.connect(_on_something_arrived)
	Combat.claim_rejected.connect(func(_peer: int, _why: int) -> void: _refused_claims += 1)
	EventBus.session_started.connect(_tell.bind("session_started"))
	EventBus.session_ended.connect(func(why: StringName) -> void: _tell("session_ended:%s" % why))
	EventBus.player_joined.connect(func(peer_id: int) -> void: _tell("joined:%d" % peer_id))
	EventBus.player_left.connect(func(peer_id: int) -> void: _tell("left:%d" % peer_id))
	EventBus.room_changed.connect(_tell.bind("room").unbind(2))
	_window = JavaScriptBridge.get_interface("window")
	_command = JavaScriptBridge.create_callback(_on_command)
	_window.smoke = _command


func _process(_delta: float) -> void:
	_frames += 1
	# The game turns drawing on again whenever its page comes into view.
	RenderingServer.render_loop_enabled = false


func _physics_process(_delta: float) -> void:
	_ticks += 1


func _on_command(arguments: Array) -> void:
	var value: String = str(arguments[1]) if arguments.size() > 1 else ""
	match str(arguments[0]):
		"look":
			pass
		"press":
			_press(value)
		"type_code":
			var field: LineEdit = _menu.get_node("%RoomCode")
			field.text = value
			field.text_changed.emit(value)
		"open_menu":
			_menu.set_open(true)
		"close_menu":
			_menu.set_open(false)
		"hold":
			Input.action_press(value)
		"release":
			Input.action_release(value)
		"shoot":
			Shooter.fire(_players.get_local_player(), _drone.get_hitboxes(HEAD)[0].global_position)
		"listen":
			_longest_silence = 0
			_heard_at = Time.get_ticks_msec()
		_:
			push_error("Unknown command: %s" % arguments[0])
	_window.smokeState = JSON.stringify(_state())


func _press(button_name: String) -> void:
	var button: Button = _menu.get_node("%" + button_name)
	if button.disabled or not button.is_visible_in_tree():
		push_error("Cannot press %s" % button_name)
	else:
		button.pressed.emit()


func _on_something_arrived() -> void:
	var now: int = Time.get_ticks_msec()
	_longest_silence = maxi(_longest_silence, now - _heard_at)
	_heard_at = now
	_heard += 1


func _tell(event: String) -> void:
	var state: Dictionary = _state()
	state["event"] = event
	print("SMOKE " + JSON.stringify(state))


## `players` holds the canonical x and z of each player by peer id, as this
## page draws them, and `monsters` how many monsters it has. `chapter` is ""
## in free roam. `frames`, `ticks` and `heard` count from the start, `now` is in ms.
func _state() -> Dictionary:
	var rooms: RoomService = NetManager.rooms
	var players: Dictionary = {}
	for child: Node in _players.get_children():
		var player: Player = child as Player
		if player != null and not player.is_queued_for_deletion():
			var at: Vector3 = player.get_world_position()
			players[player.name] = [snappedf(at.x, 0.01), snappedf(at.z, 0.01)]
	return {
		"room": RoomService.State.keys()[rooms.state],
		"problem": RoomService.Problem.keys()[rooms.problem],
		"in_trouble": rooms.is_in_trouble,
		"code": rooms.code,
		"menu_open": _menu.is_open(),
		"status": _menu.get_node("%Status").text,
		"message": _menu.get_node("%Message").text,
		"build": ProjectSettings.get_setting(RoomService.BUILD_SETTING, ""),
		"online": NetManager.is_online(),
		"id": NetManager.local_peer_id(),
		"seed": GameState.world_seed,
		"chapter": Story.state.flag(StoryState.CHAPTER),
		"step": Story.state.flag(StoryState.STEP),
		"players": players,
		"monsters": Combat.enemies.get_monsters().size(),
		"drone_health": _drone.health,
		"refused_claims": _refused_claims,
		"now": Time.get_ticks_msec(),
		"frames": _frames,
		"ticks": _ticks,
		"heard": _heard,
		"longest_silence": maxi(_longest_silence, Time.get_ticks_msec() - _heard_at),
	}


func _parse_options(arguments: PackedStringArray) -> Dictionary[String, String]:
	var options: Dictionary[String, String] = {}
	for argument: String in arguments:
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	return options
