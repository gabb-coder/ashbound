extends Node
## Pictures of what the story puts over the whole screen, and of the menu, as
## host, guest and alone. Needs a display:
##
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --resolution 960x540 \
##     --rendering-method gl_compatibility res://tests/manual/story_cards_looks.tscn \
##     -- --pictures=/tmp/pictures [--world] [--only=end_host,menu_free]
##
## The cards stand over a plain grey; --world has the real main scene behind,
## which takes longer.

const HUD_SCENE: PackedScene = preload("res://src/ui/hud.tscn")
const MENU_SCENE: PackedScene = preload("res://src/ui/lobby_menu.tscn")
const MAIN_SCENE: PackedScene = preload("res://src/main.tscn")
const SETTLE_FRAMES: int = 6

var _options: Dictionary[String, String] = {}
var _stage: Node


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		_options[argument.get_slice("=", 0).trim_prefix("--")] = argument.get_slice("=", 1)
	await get_tree().process_frame
	await _look("opening", _opening.bind(3.6))
	await _look("opening_first", _opening.bind(1.0))
	await _look("end_alone", _end.bind(&"ch1", false))
	await _look("end_guest", _end.bind(&"ch1", true))
	await _look("end_last", _end.bind(&"ch2", false))
	await _look("end_last_guest", _end.bind(&"ch2", true))
	await _look("title", _title)
	await _look("strip", _strip)
	await _look("menu_free", _menu.bind(&"", &"", false))
	await _look("menu_browser", _menu.bind(&"", &"", true))
	await _look("menu_room", _in_a_room)
	await _look("menu_story", _menu.bind(&"ch2", &"house", false))
	await _look("menu_over", _menu.bind(&"ch1", EndCard.LAST_STEP, false))
	await _look("menu_hosting", _hosting)
	get_tree().quit()


func _look(title: String, stage: Callable) -> void:
	if _options.has("only") and not _options["only"].split(",").has(title):
		return
	_clear()
	_stage = Node.new()
	add_child(_stage)
	await stage.call()
	for frame: int in SETTLE_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var size: Vector2i = get_window().size
	var path: String = "%s/%s_%d.png" % [_options["pictures"], title, size.y]
	get_viewport().get_texture().get_image().save_png(path)
	print("story_cards_looks: %s" % path)


func _clear() -> void:
	if _stage != null:
		_stage.free()
	NetManager._is_client = false
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	NetManager.leave_game()
	EndCard.forget_leaving()
	GameState.menu_open = false
	GameState.world_kind = GameState.WorldKind.FREE
	Story.state = StoryState.new()


func _parts(chapter: StringName, step: StringName) -> StoryParts:
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryChapters.prepared(chapter)
	if step != &"":
		var now: float = NetManager.session_time()
		Story.state.apply(
			{StoryState.STEP: step, StepRunner.STEP_ENTERED: step, StepRunner.STEP_MOMENT: now}
		)
	var hud: CanvasLayer = HUD_SCENE.instantiate()
	_stage.add_child(hud)
	return (hud.get_node(^"Root/StoryHud") as StoryHud).get_parts()


func _opening(age: float) -> void:
	var card: OpeningCard = _parts(&"ch2", &"").opening_card
	card.set_process(false)
	card._show_at(age)


func _end(chapter: StringName, as_guest: bool) -> void:
	if as_guest:
		multiplayer.multiplayer_peer = GuestPeer.new()
	var card: EndCard = _parts(chapter, EndCard.LAST_STEP).end_card
	await get_tree().process_frame
	card._show_at(60.0)


func _title() -> void:
	var card: TitleCard = _parts(&"ch2", &"uphill").title_card
	card.play("Cold Acre")
	card.set_process(false)
	card.modulate.a = 1.0


## A line as long as any of the chapter's, with the order over it.
func _strip() -> void:
	var line: StoryLine = StoryLine.new()
	line.speaker = "PASK"
	line.text = "Five coats gone. That is good. People take coats when they walk."
	line.hold_seconds = 60.0
	var parts: StoryParts = _parts(&"ch2", &"tile_yard")
	parts.printer._print_line(line, 20.0)
	await get_tree().create_timer(0.5).timeout


func _menu(chapter: StringName, step: StringName, in_browser: bool) -> void:
	if chapter != &"":
		GameState.world_kind = GameState.WorldKind.STORY
		Story.state = StoryChapters.prepared(chapter)
		Story.state.apply({StoryState.STEP: step})
	var menu: LobbyMenu
	if _options.has("world"):
		var main: Node = MAIN_SCENE.instantiate()
		(main.get_node(^"LobbyMenu") as LobbyMenu).in_browser = in_browser
		_stage.add_child(main)
		menu = main.get_node(^"LobbyMenu")
		await get_tree().create_timer(8.0).timeout
	else:
		menu = MENU_SCENE.instantiate()
		menu.in_browser = in_browser
		_stage.add_child(menu)
	menu.set_open(true)
	await get_tree().create_timer(menu.intro_seconds + 0.2).timeout


func _hosting() -> void:
	await _menu(&"ch1", EndCard.LAST_STEP, false)
	var menu: LobbyMenu = get_tree().get_first_node_in_group(LobbyMenu.GROUP)
	(menu.get_node(^"%Host") as Button).pressed.emit()


## The browser's menu at its fullest: a room is open, and there is news.
func _in_a_room() -> void:
	await _menu(&"ch1", EndCard.LAST_STEP, true)
	var menu: LobbyMenu = get_tree().get_first_node_in_group(LobbyMenu.GROUP)
	for shown: String in ["RoomCard", "NewCode", "Leave", "CopyLink"]:
		(menu.get_node("%" + shown) as Control).show()
	(menu.get_node(^"%Leave") as Button).disabled = false
	(menu.get_node(^"%ReopenRoom") as Control).hide()
	(menu.get_node(^"%RoomCodeShown") as Label).text = "KMPRT"
	(menu.get_node(^"%RoomNote") as Label).text = (
		"Send your friends the link or read them the code. Keep this tab open: they play on it."
	)
