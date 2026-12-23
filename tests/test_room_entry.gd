extends RoomCase
## The lobby menu in the browser: rooms by code. The rooms are real, with
## the signalling service and the connections played by the check.

const MENU_SCENE: PackedScene = preload("res://src/ui/lobby_menu.tscn")
const PEER_ID: int = 4711
const FRIEND: int = 5

var _menu: LobbyMenu
var _rooms: RoomService
var _page: FakeBrowserPage


func before_each() -> void:
	super()
	_page = FakeBrowserPage.new()
	_rooms = RoomService.new()
	_rooms.settings = settings
	_rooms.page = _page
	_rooms.mailbox = mailbox
	_rooms.make_connection = make_connection
	add_child_autofree(_rooms)
	# The checks drive the time themselves.
	_rooms.set_process(false)
	_open_menu()


func after_each() -> void:
	super()
	GameState.menu_open = false


func _open_menu() -> void:
	if _menu != null and is_instance_valid(_menu):
		_menu.free()
	_menu = MENU_SCENE.instantiate()
	_menu.in_browser = true
	(_menu.get_node("%RoomEntry") as RoomEntry).rooms = _rooms
	add_child_autofree(_menu)


func _part(node_name: String) -> Control:
	return _menu.get_node("%" + node_name)


func _text_of(node_name: String) -> String:
	return _part(node_name).get(&"text")


func _press(button_name: String) -> void:
	var button: Button = _part(button_name)
	assert_true(button.is_visible_in_tree(), "%s is on show" % button_name)
	assert_false(button.disabled, "%s can be pressed" % button_name)
	button.pressed.emit()


func _type(text: String) -> void:
	var field: LineEdit = _part("RoomCode")
	field.clear()
	field.insert_text_at_caret(text)
	field.text_changed.emit(field.text)


func _host() -> void:
	_press("Host")
	sends.answer(201, grant())


## Presses JOIN with `code` in the field, and has the service take the hello.
func _knock(code: String = CODE) -> void:
	_type(code)
	_press("Join")
	_rooms._process(0.1)
	sends.answer(202, {"iceServers": ICE_SERVERS})


func _deliver(message_data: Dictionary) -> void:
	while not pulls.is_busy():
		_rooms._process(0.1)
	pulls.answer(200, {"messages": [message_data]})


func _link_up() -> void:
	_knock()
	_deliver(listed("host", SignalKind.OFFER, offer(PEER_ID)))


## Puts `rooms` in a state that is not worth reaching the long way.
func _put_in(state: RoomService.State, problem: RoomService.Problem = RoomService.Problem.NONE) -> void:
	_rooms.code = CODE
	_rooms.state = state
	_rooms.problem = problem
	EventBus.room_changed.emit(state, CODE)


func _shown() -> PackedStringArray:
	var names: PackedStringArray = []
	for node_name: String in [
		"AddressRow", "PortRow", "Host", "RoomRow", "Join", "RoomCard", "CopyLink", "ReopenRoom",
		"NewCode", "Leave", "Roster"
	]:
		if _part(node_name).is_visible_in_tree():
			names.append(node_name)
	return names


func test_starts_with_a_room_to_open_or_a_code_to_type() -> void:
	assert_eq(_shown(), PackedStringArray(["Host", "RoomRow", "Join", "Leave", "Roster"]))
	assert_eq(_text_of("Status"), LobbyMenu.STATUS_SOLO)
	assert_eq(_text_of("Message"), "")
	assert_true((_part("Leave") as Button).disabled)
	assert_true(_part("Story").has_focus(), "what there is to begin with")


func test_a_page_that_cannot_host_offers_only_the_solo_game() -> void:
	var bare_page: BrowserPage = autofree(BrowserPage.new())
	_rooms.page = bare_page
	_open_menu()
	assert_eq(_shown(), PackedStringArray())
	assert_true(_part("Close").visible)
	assert_eq(_text_of("Message"), RoomTexts.UNAVAILABLE)
	EventBus.player_joined.emit(FRIEND)
	assert_eq(_shown(), PackedStringArray(), "nothing brings them back")
	_rooms.page = _page


func test_hosting_shows_the_code_and_the_link() -> void:
	_press("Host")
	assert_eq(_text_of("Status"), RoomTexts.STATUS_OPENING)
	assert_true((_part("Join") as Button).disabled)
	assert_eq(_text_of("Leave"), LobbyMenu.CANCEL_TEXT)
	sends.answer(201, grant())
	assert_eq(_shown(), PackedStringArray(["RoomCard", "CopyLink", "NewCode", "Leave", "Roster"]))
	assert_eq(_text_of("RoomCodeShown"), CODE)
	assert_eq(_text_of("Status"), RoomTexts.STATUS_OPEN % [CODE, 1, GameState.MAX_PLAYERS])
	assert_eq(_text_of("RoomNote"), RoomTexts.NOTE_OPEN)
	assert_eq(_text_of("Leave"), RoomTexts.END)
	_press("CopyLink")
	assert_eq(_page.copied, _page.room_link(CODE))
	assert_eq(_text_of("CopyLink"), RoomTexts.COPIED)


func test_the_copy_button_can_be_used_again() -> void:
	(_menu.get_node("%RoomEntry") as RoomEntry).copied_seconds = 0.05
	_host()
	_press("CopyLink")
	await wait_seconds(0.15)
	assert_eq(_text_of("CopyLink"), RoomTexts.COPY)


func test_a_browser_that_refuses_to_copy_is_no_dead_end() -> void:
	_page.refuses_copying = true
	_host()
	_press("CopyLink")
	assert_eq(_text_of("CopyLink"), RoomTexts.COPY)
	assert_eq(_text_of("Message"), RoomTexts.COPY_FAILED)
	_page.refuses_copying = false
	_press("CopyLink")
	assert_eq(_text_of("Message"), "")


func test_the_host_sees_friends_come_and_the_room_fill_up() -> void:
	_host()
	for peer_id: int in range(FRIEND, FRIEND + GameState.MAX_PLAYERS - 1):
		GameState.add_player(peer_id)
	assert_eq(
		_text_of("Status"),
		RoomTexts.STATUS_OPEN % [CODE, GameState.MAX_PLAYERS, GameState.MAX_PLAYERS]
	)
	assert_eq(_text_of("RoomNote"), RoomTexts.NOTE_FULL)
	GameState.remove_player(FRIEND)
	assert_eq(_text_of("RoomNote"), RoomTexts.NOTE_OPEN)


func test_no_code_to_be_had() -> void:
	_press("Host")
	sends.answer(503)
	assert_eq(_text_of("Message"), RoomTexts.PROBLEMS[RoomService.Problem.SERVICE_DOWN])
	assert_eq(_text_of("Status"), LobbyMenu.STATUS_SOLO)
	assert_false((_part("Host") as Button).disabled, "can try again")


func test_asking_for_a_code_can_be_cancelled() -> void:
	_press("Host")
	_press("Leave")
	assert_eq(_text_of("Status"), LobbyMenu.STATUS_SOLO)
	assert_eq(_text_of("Message"), "")
	assert_false(NetManager.is_online())


func test_the_host_hears_that_nobody_new_can_join() -> void:
	_host()
	_rooms.is_in_trouble = true
	EventBus.room_changed.emit(_rooms.state, CODE)
	assert_eq(_text_of("Message"), RoomTexts.IN_TROUBLE)
	assert_true(_part("RoomCard").visible)
	_rooms.is_in_trouble = false
	EventBus.room_changed.emit(_rooms.state, CODE)
	assert_eq(_text_of("Message"), "")


func test_a_closed_room_can_be_opened_again() -> void:
	settings.close_seconds = 1.0
	_host()
	for _i: int in 20:
		_rooms._process(0.1)
	assert_eq(_rooms.state, RoomService.State.CLOSED)
	assert_eq(_text_of("Status"), RoomTexts.STATUS_CLOSED % [1, GameState.MAX_PLAYERS])
	assert_eq(_text_of("Message"), RoomTexts.CLOSED)
	assert_eq(_text_of("RoomNote"), RoomTexts.NOTE_CLOSED)
	assert_eq(_shown(), PackedStringArray(["RoomCard", "ReopenRoom", "Leave", "Roster"]))
	_press("ReopenRoom")
	assert_eq(_text_of("Status"), RoomTexts.STATUS_OPENING)
	assert_true((_part("ReopenRoom") as Button).disabled)
	assert_eq(_text_of("Leave"), RoomTexts.END, "it would end the session, not only the asking")
	sends.answer(200, grant("ZZZ999"))
	assert_eq(_text_of("RoomCodeShown"), "ZZZ999")
	assert_true(_part("CopyLink").visible)


func test_the_host_can_change_the_code() -> void:
	_host()
	assert_eq(_text_of("Message"), "")
	_press("NewCode")
	assert_eq(_text_of("Status"), RoomTexts.STATUS_OPENING)
	assert_false(_part("NewCode").visible)
	sends.answer(201, grant("ZZZ999"))
	assert_eq(_text_of("RoomCodeShown"), "ZZZ999")
	assert_eq(_text_of("Message"), RoomTexts.CODE_CHANGED)
	assert_true(_part("NewCode").visible)
	EventBus.room_changed.emit(_rooms.state, "ZZZ999")
	assert_eq(_text_of("Message"), "", "said once")
	NetManager.leave_game()
	_host()
	assert_eq(_text_of("RoomCodeShown"), CODE)
	assert_eq(_text_of("Message"), "", "another session's code is no change")


func test_a_room_that_does_not_reopen_says_why() -> void:
	_put_in(RoomService.State.CLOSED, RoomService.Problem.SERVICE_DOWN)
	assert_eq(_text_of("Message"), RoomTexts.PROBLEMS[RoomService.Problem.SERVICE_DOWN])
	assert_false((_part("ReopenRoom") as Button).disabled)


func test_ending_the_room_goes_back_to_solo() -> void:
	_host()
	_press("Leave")
	assert_false(NetManager.is_online())
	assert_eq(_text_of("Status"), LobbyMenu.STATUS_SOLO)
	assert_eq(_text_of("Message"), "")
	assert_eq(_shown(), PackedStringArray(["Host", "RoomRow", "Join", "Leave", "Roster"]))


func test_joining_a_friend() -> void:
	_knock()
	assert_eq(_text_of("Status"), RoomTexts.STATUS_LOOKING % CODE)
	assert_eq(_text_of("Message"), RoomTexts.LOOKING)
	assert_false((_part("RoomCode") as LineEdit).editable)
	assert_eq(_text_of("Leave"), LobbyMenu.CANCEL_TEXT)
	_deliver(listed("host", SignalKind.OFFER, offer(PEER_ID)))
	assert_eq(_text_of("Status"), RoomTexts.STATUS_LINKING)
	assert_eq(_text_of("Message"), "")
	EventBus.session_started.emit()
	GameState.add_player(NetManager.HOST_PEER_ID)
	assert_eq(_text_of("Status"), RoomTexts.STATUS_JOINED % [CODE, 1, GameState.MAX_PLAYERS])
	assert_eq(_shown(), PackedStringArray(["RoomCard", "CopyLink", "Leave", "Roster"]))
	assert_eq(_text_of("RoomNote"), RoomTexts.NOTE_JOINED)
	assert_eq(_text_of("Leave"), RoomTexts.LEAVE)
	for peer_id: int in range(FRIEND, FRIEND + GameState.MAX_PLAYERS - 1):
		GameState.add_player(peer_id)
	assert_eq(_text_of("RoomNote"), RoomTexts.NOTE_JOINED_FULL)


func test_enter_in_the_code_field_joins() -> void:
	_type(CODE)
	(_part("RoomCode") as LineEdit).text_submitted.emit(CODE)
	assert_eq(_rooms.state, RoomService.State.LOOKING)


func test_typing_goes_on_where_it_was_after_a_try_that_failed() -> void:
	var field: LineEdit = _part("RoomCode")
	field.grab_focus()
	field.edit()
	_type_keys("ABC")
	_push_key(KEY_ENTER)
	assert_eq(_text_of("Message"), RoomTexts.BAD_CODE)
	_type_keys("234")
	assert_eq(field.text, CODE, "the rest of it")
	_push_key(KEY_ENTER)
	assert_eq(_rooms.state, RoomService.State.LOOKING)
	_type_keys("X")
	assert_eq(field.text, CODE, "not while looking for it")
	_rooms._process(0.1)
	sends.answer(503)
	assert_eq(_rooms.state, RoomService.State.IDLE)
	_type_keys("ZZZ999")
	assert_eq(field.text, "ZZZ999", "in place of the one that failed")
	_push_key(KEY_ENTER)
	assert_eq(_rooms.state, RoomService.State.LOOKING)
	assert_eq(_rooms.code, "ZZZ999")


func _type_keys(text: String) -> void:
	for character: String in text:
		_push_key(OS.find_keycode_from_string(character), character.unicode_at(0))


func _push_key(keycode: Key, unicode: int = 0) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.unicode = unicode
	event.pressed = true
	get_viewport().push_input(event)


func test_cancelling_a_join() -> void:
	_knock()
	_press("Leave")
	assert_eq(_rooms.state, RoomService.State.IDLE)
	_link_up()
	_press("Leave")
	assert_eq(_rooms.state, RoomService.State.IDLE)
	assert_eq(_text_of("Message"), "")
	assert_false((_part("Join") as Button).disabled)
	assert_eq(_text_of("RoomCode"), CODE, "ready for another try")


func test_a_code_that_cannot_be_one_is_not_looked_for() -> void:
	_press("Join")
	assert_eq(_text_of("Message"), RoomTexts.NO_CODE)
	_type("ABC")
	_press("Join")
	assert_eq(_text_of("Message"), RoomTexts.BAD_CODE)
	assert_eq(_rooms.state, RoomService.State.IDLE)
	_knock()
	assert_eq(_text_of("Message"), RoomTexts.LOOKING, "a good one clears it")


func test_the_field_takes_a_code_in_any_form() -> void:
	for typed: String in ["abc-234", " ABC 234 ", "ABC2345", "https://game.example/?room=abc234"]:
		_type(typed)
		assert_eq(_text_of("RoomCode"), CODE, typed)


func test_pasting_replaces_the_code() -> void:
	_type("ZZZ")
	_page.pasted.emit(CODE)
	assert_eq(_text_of("RoomCode"), "ZZZ", "meant for something else")
	_part("RoomCode").grab_focus()
	_page.pasted.emit("https://game.example/?room=abc234")
	assert_eq(_text_of("RoomCode"), CODE)
	_put_in(RoomService.State.LOOKING)
	_page.pasted.emit("ZZZ999")
	assert_eq(_text_of("RoomCode"), CODE, "not while looking for it")


func test_typing_in_the_middle_of_a_code_stays_there() -> void:
	var field: LineEdit = _part("RoomCode")
	_type("AC234")
	field.caret_column = 1
	field.insert_text_at_caret("b")
	field.text_changed.emit(field.text)
	assert_eq(field.text, CODE)
	assert_eq(field.caret_column, 2)


func test_an_invite_link_fills_in_the_code_and_waits_for_a_press() -> void:
	_page.search = "?room=abc234"
	_open_menu()
	assert_eq(_text_of("RoomCode"), CODE)
	assert_eq(_text_of("Message"), RoomTexts.INVITED % CODE)
	assert_true(_part("Join").has_focus())
	assert_eq(_rooms.state, RoomService.State.IDLE)


func test_every_way_a_join_can_fail_is_told_and_can_be_tried_again() -> void:
	for problem: RoomService.Problem in RoomService.Problem.values():
		if problem == RoomService.Problem.NONE:
			continue
		_put_in(RoomService.State.LOOKING)
		_press("Close")
		_put_in(RoomService.State.IDLE, problem)
		assert_true(_menu.is_open(), "comes back so that it is read")
		assert_eq(_text_of("Message"), RoomTexts.PROBLEMS[problem])
		assert_false((_part("Join") as Button).disabled)


func test_a_host_that_closes_while_linking_is_told() -> void:
	_link_up()
	_press("Close")
	_deliver(listed("host", SignalKind.REFUSED, {"reason": SignalKind.REASON_CLOSED}))
	assert_true(_menu.is_open())
	assert_eq(_text_of("Message"), RoomTexts.PROBLEMS[RoomService.Problem.CLOSED])


func test_losing_the_host_offers_the_same_room_again() -> void:
	_link_up()
	EventBus.session_started.emit()
	_press("Close")
	NetManager._on_server_disconnected()
	assert_true(_menu.is_open())
	assert_eq(_text_of("Message"), RoomTexts.HOST_GONE)
	assert_eq(_text_of("RoomCode"), CODE)
	_press("Join")
	assert_eq(_text_of("Status"), RoomTexts.STATUS_LOOKING % CODE)


func test_a_silent_host_is_named_in_the_menu_too() -> void:
	_link_up()
	EventBus.session_started.emit()
	NetManager._host_pulse.tick(NetManager._host_pulse.silent_after_seconds)
	EventBus.host_silent_changed.emit(true)
	assert_eq(_text_of("Message"), RoomTexts.HOST_SILENT)
	NetManager.links.arrived.emit()
	NetManager._host_pulse.tick(0.0)
	EventBus.host_silent_changed.emit(false)
	assert_eq(_text_of("Message"), "")


func test_the_keyboard_keeps_a_place_when_its_button_goes() -> void:
	_part("Host").grab_focus()
	_host()
	assert_true(_part("Close").has_focus())
	_part("CopyLink").grab_focus()
	NetManager.leave_game()
	assert_true(_part("Close").has_focus())


func test_a_closed_menu_takes_no_keys_from_the_game() -> void:
	_part("Host").grab_focus()
	_press("Host")
	_press("Close")
	_part("Close").release_focus()
	sends.answer(201, grant())
	assert_null(get_viewport().gui_get_focus_owner())


func test_a_host_whose_story_is_another_version_is_named_as_the_reason() -> void:
	_link_up()
	EventBus.session_started.emit()
	_press("Close")
	NetManager.end_session(NetManager.END_OTHER_VERSION)
	assert_true(_menu.is_open())
	assert_eq(_text_of("Message"), RoomTexts.PROBLEMS[RoomService.Problem.OTHER_BUILD])
