extends GutTest
## The lobby menu on one peer: what it shows and what its buttons do. A
## client really connecting through it is covered by
## tests/manual/lobby_smoke.sh, and rooms in the browser by
## test_room_entry.gd.

const MENU_SCENE: PackedScene = preload("res://src/ui/lobby_menu.tscn")
const TEST_PORT: int = 47791
const TEST_ADDRESS: String = "127.0.0.1"
const OTHER: int = 5

var _menu: LobbyMenu


func before_each() -> void:
	_menu = _make_menu(true)


func after_each() -> void:
	NetManager.leave_game()
	GameState.menu_open = false
	GameState.arcade_feedback = false


func _make_menu(open_on_start: bool) -> LobbyMenu:
	var menu: LobbyMenu = MENU_SCENE.instantiate()
	menu.open_on_start = open_on_start
	add_child_autofree(menu)
	menu.get_node("%Port").value = TEST_PORT
	menu.get_node("%Address").text = TEST_ADDRESS
	return menu


func _press(button_name: String) -> void:
	var button: Button = _menu.get_node("%" + button_name)
	assert_false(button.disabled, "%s can be pressed" % button_name)
	button.pressed.emit()


func _text_of(label_name: String) -> String:
	return _menu.get_node("%" + label_name).text


func _disabled(button_name: String) -> bool:
	return _menu.get_node("%" + button_name).disabled


func _press_escape() -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	_menu._unhandled_input(event)


func test_starts_open_and_solo() -> void:
	assert_true(_menu.is_open())
	assert_true(GameState.menu_open)
	assert_eq(_text_of("Status"), LobbyMenu.STATUS_SOLO)
	assert_eq(_text_of("Message"), "")
	assert_false(_disabled("Host"))
	assert_false(_disabled("Join"))
	assert_true(_disabled("Leave"))


func test_first_suggests_the_story_and_later_going_back_to_the_game() -> void:
	assert_eq(get_viewport().gui_get_focus_owner(), _menu.get_node("%Story"))
	_menu.set_open(false)
	_menu.set_open(true)
	assert_eq(get_viewport().gui_get_focus_owner(), _menu.get_node("%Close"))


func test_can_start_closed() -> void:
	_menu.free()
	_menu = _make_menu(false)
	assert_false(_menu.is_open())
	assert_false(GameState.menu_open)


func test_fields_start_with_the_default_address_and_port() -> void:
	_menu.free()
	_menu = MENU_SCENE.instantiate()
	add_child_autofree(_menu)
	assert_eq(_menu.get_node("%Address").text, NetManager.default_address)
	assert_eq(int(_menu.get_node("%Port").value), NetManager.default_port)


func test_escape_closes_and_reopens() -> void:
	watch_signals(EventBus)
	_press_escape()
	assert_false(_menu.is_open())
	assert_false(GameState.menu_open)
	assert_signal_emitted_with_parameters(EventBus, "menu_visibility_changed", [false])
	_press_escape()
	assert_true(_menu.is_open())
	assert_true(GameState.menu_open)


func test_close_button_closes() -> void:
	_press("Close")
	assert_false(_menu.is_open())
	assert_false(GameState.menu_open)


func test_clicking_beside_the_panel_closes() -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_menu.get_node("%Backdrop").gui_input.emit(click)
	assert_false(_menu.is_open())


func test_arcade_feedback_switch_starts_off_and_sets_the_players_choice() -> void:
	var switch: CheckButton = _menu.get_node("%ArcadeFeedback")
	assert_false(switch.button_pressed)
	assert_string_ends_with(switch.text, LobbyMenu.OFF_TEXT)
	switch.button_pressed = true
	assert_true(GameState.arcade_feedback)
	assert_string_ends_with(switch.text, LobbyMenu.ON_TEXT)
	switch.button_pressed = false
	assert_false(GameState.arcade_feedback)
	assert_string_ends_with(switch.text, LobbyMenu.OFF_TEXT)


func test_arcade_feedback_switch_shows_a_choice_already_made() -> void:
	GameState.arcade_feedback = true
	var menu: LobbyMenu = _make_menu(true)
	assert_true((menu.get_node("%ArcadeFeedback") as CheckButton).button_pressed)


func test_freeing_the_menu_gives_control_back() -> void:
	_menu.free()
	assert_false(GameState.menu_open)


func test_host_button_starts_a_session_on_the_chosen_port() -> void:
	_press("Host")
	assert_true(NetManager.is_online())
	assert_true(NetManager.is_host())
	assert_eq(
		_text_of("Status"), LobbyMenu.STATUS_HOSTING % [TEST_PORT, 1, GameState.MAX_PLAYERS]
	)
	assert_true(_menu.is_open(), "stays open so the status can be read")
	assert_true(_disabled("Host"))
	assert_true(_disabled("Join"))
	assert_false(_disabled("Leave"))
	assert_false(_menu.get_node("%Address").editable)
	assert_false(_menu.get_node("%Port").editable)


func test_status_counts_players_as_they_come_and_go() -> void:
	_press("Host")
	GameState.add_player(OTHER)
	assert_eq(
		_text_of("Status"), LobbyMenu.STATUS_HOSTING % [TEST_PORT, 2, GameState.MAX_PLAYERS]
	)
	GameState.remove_player(OTHER)
	assert_eq(
		_text_of("Status"), LobbyMenu.STATUS_HOSTING % [TEST_PORT, 1, GameState.MAX_PLAYERS]
	)


func test_leave_button_returns_to_solo() -> void:
	_press("Host")
	_press("Leave")
	assert_false(NetManager.is_online())
	assert_eq(_text_of("Status"), LobbyMenu.STATUS_SOLO)
	assert_eq(_text_of("Message"), "")
	assert_false(_disabled("Host"))
	assert_true(_disabled("Leave"))
	assert_true(_menu.get_node("%Address").editable)


func test_hosting_on_a_taken_port_says_so() -> void:
	var blocker: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	assert_eq(blocker.create_server(TEST_PORT), OK)
	_press("Host")
	blocker.close()
	assert_false(NetManager.is_online())
	assert_eq(_text_of("Message"), LobbyMenu.MESSAGE_HOST_FAILED % TEST_PORT)
	assert_eq(_text_of("Status"), LobbyMenu.STATUS_SOLO)
	assert_false(_disabled("Host"), "can try again")


func test_join_button_starts_connecting_and_can_be_cancelled() -> void:
	_press("Join")
	assert_true(NetManager.is_online())
	assert_false(NetManager.is_host())
	assert_eq(_text_of("Status"), LobbyMenu.STATUS_CONNECTING % [TEST_ADDRESS, TEST_PORT])
	assert_eq(_menu.get_node("%Leave").text, LobbyMenu.CANCEL_TEXT)
	assert_true(_disabled("Join"))
	_press("Leave")
	assert_false(NetManager.is_online())
	assert_eq(_text_of("Status"), LobbyMenu.STATUS_SOLO)
	assert_eq(_menu.get_node("%Leave").text, LobbyMenu.LEAVE_TEXT)


func test_join_needs_an_address() -> void:
	_menu.get_node("%Address").text = "   "
	_press("Join")
	assert_false(NetManager.is_online())
	assert_eq(_text_of("Message"), LobbyMenu.MESSAGE_NO_ADDRESS)


func test_failed_connection_reopens_the_menu_with_the_reason() -> void:
	_press("Join")
	_press("Close")
	NetManager._on_connection_failed()
	assert_true(_menu.is_open())
	assert_eq(_text_of("Message"), LobbyMenu.MESSAGE_CONNECTION_FAILED % [TEST_ADDRESS, TEST_PORT])
	assert_eq(_text_of("Status"), LobbyMenu.STATUS_SOLO)
	assert_false(_disabled("Join"), "can try again")


func test_host_disconnecting_reopens_the_menu_with_the_reason() -> void:
	_press("Join")
	_press("Close")
	NetManager._on_server_disconnected()
	assert_true(_menu.is_open())
	assert_eq(_text_of("Message"), LobbyMenu.MESSAGE_HOST_DISCONNECTED)


func test_a_host_with_another_version_is_named_as_the_reason() -> void:
	_press("Join")
	_press("Close")
	NetManager.end_session(NetManager.END_OTHER_VERSION)
	assert_true(_menu.is_open())
	assert_eq(_text_of("Message"), LobbyMenu.MESSAGE_OTHER_VERSION)


func test_starts_closed_after_a_story_was_put_in_place() -> void:
	_menu.free()
	Story.menu_starts_closed = true
	_menu = _make_menu(true)
	assert_false(_menu.is_open())
	assert_false(Story.menu_starts_closed)


func test_leaving_on_purpose_does_not_reopen_the_menu() -> void:
	_press("Host")
	_press("Close")
	NetManager.leave_game()
	assert_false(_menu.is_open())


func test_a_new_attempt_clears_the_old_message() -> void:
	_menu.get_node("%Address").text = ""
	_press("Join")
	_press("Host")
	assert_eq(_text_of("Message"), "")


func test_slides_in_each_time_it_opens() -> void:
	var content: Control = _menu.get_node("%Content")
	assert_eq(content.modulate.a, 0.0, "starts hidden")
	assert_eq(content.position.x, -_menu.intro_slide)
	await wait_seconds(_menu.intro_seconds + 0.1)
	assert_eq(content.modulate.a, 1.0)
	assert_almost_eq(content.position.x, 0.0, 0.01)

	_menu.set_open(false)
	_menu.set_open(true)
	assert_eq(content.modulate.a, 0.0, "plays again on reopening")
	await wait_seconds(_menu.intro_seconds + 0.1)
	assert_eq(content.modulate.a, 1.0)


func test_roster_shows_a_card_for_every_slot() -> void:
	var roster: LobbyRoster = _menu.get_node("Content/Roster")
	var empty: String = LobbyRoster.EMPTY_TEXT
	assert_eq(roster.get_slot_texts(), PackedStringArray(["P1", empty, empty, empty]), "solo")

	_press("Host")
	GameState.add_player(OTHER)
	assert_eq(roster.get_slot_texts(), PackedStringArray(["P1", "P2", empty, empty]))
	assert_eq(SquadNames.tag_of(OTHER), "")
	assert_eq(SquadNames.tag_of(NetManager.local_peer_id()), SquadNames.TAG_YOU)

	GameState.remove_player(OTHER)
	assert_eq(roster.get_slot_texts(), PackedStringArray(["P1", empty, empty, empty]))


func _make_browser_menu() -> void:
	_menu.free()
	_menu = MENU_SCENE.instantiate()
	_menu.in_browser = true
	add_child_autofree(_menu)


func test_the_desktop_menu_offers_a_session() -> void:
	for node_name: String in ["Host", "Join", "Leave", "AddressRow", "PortRow", "Roster"]:
		assert_true(_menu.get_node("%" + node_name).visible, node_name)
	for node_name: String in ["RoomRow", "RoomCard"]:
		assert_false(_menu.get_node("%" + node_name).visible, node_name)


func test_escape_only_opens_the_browser_menu() -> void:
	_make_browser_menu()
	_press("Close")
	assert_false(_menu.is_open())
	_press_escape()
	assert_true(_menu.is_open())
	_press_escape()
	assert_true(_menu.is_open(), "the browser would not give the mouse back")


func _browser_pointer() -> BrowserPointer:
	for child: Node in _menu.get_children():
		if child is BrowserPointer:
			return child
	return null


func test_the_browser_menu_opens_when_the_mouse_is_taken_away() -> void:
	_make_browser_menu()
	_press("Close")
	assert_true(_browser_pointer().wants_mouse(), "a click asks for the mouse")
	_browser_pointer().set_held(true)
	assert_false(_menu.is_open())
	assert_false(_browser_pointer().wants_mouse())
	_browser_pointer().set_held(false)
	assert_true(_menu.is_open())
	assert_false(_browser_pointer().wants_mouse(), "the menu needs it free")
