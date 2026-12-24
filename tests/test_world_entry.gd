extends GutTest
## Choosing the story or free roam in the lobby menu, with the real main
## scene: which is being played, when it can be changed, and what a story
## that would be lost asks first.

const MAIN_SCENE: PackedScene = preload("res://src/main.tscn")
const TEST_PORT: int = 47833
const ONE: String = "CHAPTER 1  -  THE LID"
const TWO: String = "CHAPTER 2  -  COLD ACRE"

var _holder: Node


func before_each() -> void:
	GameState.ground_seed = 77
	_holder = Node.new()
	add_child_autofree(_holder)
	var main: Node = MAIN_SCENE.instantiate()
	main.name = "Main"
	_holder.add_child(main)
	await wait_physics_frames(2)


func after_each() -> void:
	NetManager.leave_game()
	GameState.reset()
	GameState.world_kind = GameState.WorldKind.FREE
	GameState.menu_open = false
	Story.state = StoryState.new()
	Story.menu_starts_closed = false
	Combat.player_health.reset()
	WorldOrigin.reset()


func _menu() -> LobbyMenu:
	return _holder.get_node("Main/LobbyMenu")


func _button(button_name: String) -> Button:
	return _menu().get_node("%" + button_name)


func _press(button_name: String) -> void:
	assert_false(_button(button_name).disabled, "%s can be pressed" % button_name)
	_button(button_name).pressed.emit()


func _marks() -> Array[bool]:
	var marks: Array[bool] = []
	for button_name: String in ["Story", "ColdAcre", "FreeRoam"]:
		marks.append((_button(button_name).get_node(^"Playing") as Control).visible)
	return marks


## Alone, at the end of Chapter 1, back in the menu.
func _finish_the_first_chapter() -> void:
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")
	Story.state.apply({StoryState.STEP: EndCard.LAST_STEP})
	_menu().set_open(true)


func _note() -> String:
	return (_menu().get_node("%WorldNote") as Label).text


func test_the_story_comes_first_and_free_roam_is_what_is_played() -> void:
	assert_lt(_button("Story").get_index(), _button("ColdAcre").get_index())
	assert_lt(_button("ColdAcre").get_index(), _button("FreeRoam").get_index())
	assert_lt(_button("FreeRoam").get_index(), _button("Host").get_index())
	assert_eq(_marks(), [false, false, true] as Array[bool])
	assert_eq(_note(), WorldEntry.NOTE_START)


func test_choosing_free_roam_in_free_roam_goes_back_to_it() -> void:
	var main: Node = _holder.get_node("Main")
	_press("FreeRoam")
	assert_false(_menu().is_open())
	await wait_physics_frames(2)
	assert_eq(_holder.get_node("Main"), main, "as it was")


func test_the_story_starts_at_once_with_the_menu_closed() -> void:
	_press("Story")
	await wait_physics_frames(3)
	assert_true(Story.is_active())
	assert_false(_menu().is_open())
	assert_false(GameState.menu_open)
	assert_false(Story.menu_starts_closed, "only for that one")
	_menu().set_open(true)
	assert_eq(_marks(), [true, false, false] as Array[bool])
	var story_hud: StoryHud = _holder.get_node("Main/HUD/Root/StoryHud")
	assert_not_null(story_hud.get_parts())


func test_each_button_bears_its_chapters_name() -> void:
	var texts: Dictionary[String, String] = {"ch1": ONE, "ch2": TWO}
	assert_eq(_button("Story").text, ONE)
	assert_eq(_button("ColdAcre").text, TWO)
	for chapter: String in texts:
		var title: String = ChapterData.named(chapter).title.to_upper()
		assert_true(texts[chapter].ends_with("  -  " + title), chapter)


func test_the_second_chapter_starts_from_the_menu_too() -> void:
	_press("ColdAcre")
	await wait_physics_frames(3)
	assert_eq(Story.state.flag(StoryState.CHAPTER), &"ch2")
	assert_eq(Story.state.flag(&"vent.two"), &"lidded", "with the first behind it")
	assert_false(_menu().is_open())
	_menu().set_open(true)
	assert_eq(_marks(), [false, true, false] as Array[bool])
	_press("Story")
	assert_eq(_button("Story").text, WorldEntry.OTHER_CHAPTER_TEXT)
	_press("ColdAcre")
	assert_eq(_button("Story").text, ONE)
	assert_eq(_button("ColdAcre").text, WorldEntry.AGAIN_TEXT)


func test_from_the_end_of_a_chapter_the_menu_goes_on_to_the_next() -> void:
	_finish_the_first_chapter()
	var main: Node = _holder.get_node("Main")
	assert_eq(_button("ColdAcre").text, "GO ON TO COLD ACRE")
	_press("ColdAcre")
	assert_eq(Story.state.flag(StoryState.CHAPTER), &"ch2")
	assert_false(_menu().is_open())
	assert_false(GameState.menu_open)
	await wait_physics_frames(3)
	assert_eq(_holder.get_node("Main"), main, "in the scene it is in")
	_menu().set_open(true)
	assert_eq(_button("ColdAcre").text, TWO)


func test_a_host_can_take_the_crew_on_from_the_menu() -> void:
	_finish_the_first_chapter()
	_menu().get_node("%Port").value = TEST_PORT
	_press("Host")
	assert_true(_button("Story").disabled)
	assert_false(_button("ColdAcre").disabled)
	assert_eq(_note(), WorldEntry.NOTE_GO_ON)
	_press("ColdAcre")
	assert_eq(Story.state.flag(StoryState.CHAPTER), &"ch2")
	assert_true(NetManager.is_online())


func test_the_menu_keeps_up_with_a_chapter_that_ends_behind_it() -> void:
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")
	_menu().set_open(true)
	assert_eq(_button("ColdAcre").text, TWO)
	Story.change({StoryState.STEP: EndCard.LAST_STEP})
	assert_eq(_button("ColdAcre").text, "GO ON TO COLD ACRE")


func test_a_story_under_way_is_given_up_only_on_a_second_press() -> void:
	_press("Story")
	await wait_physics_frames(3)
	var main: Node = _holder.get_node("Main")
	_menu().set_open(true)
	assert_eq(_note(), WorldEntry.NOTE_INVITE)
	_press("Story")
	assert_eq(_button("Story").text, WorldEntry.AGAIN_TEXT)
	_press("FreeRoam")
	assert_eq(_button("Story").text, ONE)
	assert_eq(_button("FreeRoam").text, WorldEntry.GIVE_UP_TEXT)
	_menu().set_open(false)
	_menu().set_open(true)
	assert_eq(_button("FreeRoam").text, WorldEntry.FREE_TEXT, "closing takes it back")
	await wait_physics_frames(2)
	assert_eq(_holder.get_node("Main"), main)
	_press("FreeRoam")
	_press("FreeRoam")
	await wait_physics_frames(3)
	assert_false(Story.is_active())
	assert_false(_menu().is_open())


func test_joining_a_friend_does_not_lose_a_story_unasked() -> void:
	Story.start_story()
	await wait_physics_frames(3)
	_menu().set_open(true)
	var text: String = _button("Join").text
	_press("Join")
	assert_false(NetManager.is_online() or _button("Join").disabled, "still here")
	assert_eq(_button("Join").text, WorldEntry.GIVE_UP_TEXT)
	_press("Story")
	assert_eq(_button("Join").text, text, "asked about one thing at a time")
	_press("Join")
	_menu().set_open(false)
	assert_eq(_button("Join").text, text, "forgotten with the menu")
	_press("Join")
	_press("Join")
	assert_true(_button("Join").disabled, "on the way")
	assert_eq(_button("Join").text, text)


func test_from_free_roam_a_friend_is_joined_at_once() -> void:
	_press("Join")
	assert_true(_button("Join").disabled)


func test_a_first_press_is_forgotten_after_a_while() -> void:
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")
	(_menu().get_node("%WorldEntry") as WorldEntry).second_press_seconds = 0.1
	_press("Story")
	assert_eq(_button("Story").text, WorldEntry.AGAIN_TEXT)
	await wait_seconds(0.3)
	assert_eq(_button("Story").text, ONE)


func test_nothing_else_takes_a_storys_place_unasked() -> void:
	var button: Button = Button.new()
	button.text = "TRY-OUT"
	add_child_autofree(button)
	var entry: WorldEntry = _menu().get_node("%WorldEntry")
	assert_true(entry.may_leave(button), "free roam is not lost")
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")
	assert_false(entry.may_leave(button))
	assert_eq(button.text, WorldEntry.GIVE_UP_TEXT)
	entry.forget_press()
	assert_eq(button.text, "TRY-OUT")
	assert_false(entry.may_leave(button))
	assert_true(entry.may_leave(button), "asked twice")
	assert_eq(button.text, "TRY-OUT")


func test_a_finished_story_is_started_again_without_asking() -> void:
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")
	Story.state.apply({StoryState.STEP: EndCard.LAST_STEP})
	_menu().set_open(true)
	_press("Story")
	await wait_physics_frames(3)
	assert_eq(Story.state.flag(StoryState.STEP), &"walk_in")


func test_neither_can_be_chosen_in_a_session() -> void:
	_menu().get_node("%Port").value = TEST_PORT
	_press("Host")
	assert_true(_button("Story").disabled)
	assert_true(_button("ColdAcre").disabled)
	assert_true(_button("FreeRoam").disabled)
	assert_eq(_marks(), [false, false, true] as Array[bool], "still says what is played")
	assert_eq(_note(), WorldEntry.NOTE_ONLINE)
	_press("Leave")
	assert_false(_button("Story").disabled)


func test_a_guest_sees_what_its_host_plays() -> void:
	Story.state = StoryState.new_story(&"ch1")
	GameState.world_kind = GameState.WorldKind.STORY
	_menu().set_open(true)
	assert_eq(_marks(), [true, false, false] as Array[bool])


func test_the_end_of_a_chapter_can_ask_for_the_menu() -> void:
	_menu().set_open(false)
	EventBus.menu_requested.emit()
	assert_true(_menu().is_open())
