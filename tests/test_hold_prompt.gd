extends HandsCase
## The prompt for holding E: what it says, how full its bar is, and when it
## gives way.

const PROMPT_SCENE: PackedScene = preload("res://src/ui/story/hold_prompt.tscn")
const TAKE: StringName = &"take.lid.a"
const PACK: StringName = &"pack.vent.two"

var prompt: HudHoldPrompt


func before_each() -> void:
	super()
	prompt = PROMPT_SCENE.instantiate()
	add_child_autofree(prompt)


func test_names_what_is_in_reach() -> void:
	assert_eq(prompt.get_prompt_text(), "")
	EventBus.local_hold_target_changed.emit(TAKE)
	assert_eq(prompt.get_prompt_text(), "Hold E  -  Take a lid")
	EventBus.local_hold_target_changed.emit(&"")
	assert_eq(prompt.get_prompt_text(), "")


func test_the_bar_fills_with_the_hold() -> void:
	EventBus.local_hold_target_changed.emit(TAKE)
	assert_eq(prompt.get_share(), 0.0)
	Story.set_hold(TAKE, [LOCAL], now() - 1.0, now() + 3.0, false)
	assert_almost_eq(prompt.get_share(), 0.25, 0.02)
	Story.set_hold(TAKE, [LOCAL], now() - 5.0, now() - 1.0, false)
	assert_eq(prompt.get_share(), 1.0, "Never past full")


func test_the_bar_shows_what_was_done_before() -> void:
	Story.change({HoldYard.VENT: StoryState.LID_SET, HoldYard.PACKED: 0.4})
	EventBus.local_hold_target_changed.emit(PACK)
	assert_almost_eq(prompt.get_share(), 0.4, 0.001)
	add_teammate(TEAMMATE, HoldYard.VENT_AT)
	ask(TEAMMATE, PACK)
	assert_almost_eq(prompt.get_share(), 0.4, 0.03, "Goes on from there")


func test_says_how_to_put_a_lid_down() -> void:
	assert_eq(prompt.get_put_down_text(), "")
	give(LOCAL)
	assert_eq(prompt.get_put_down_text(), "E  -  Put the lid down")
	EventBus.local_hold_target_changed.emit(&"set.vent.two")
	assert_eq(prompt.get_put_down_text(), "Tap E  -  Put the lid down")
	assert_eq(prompt.get_prompt_text(), "Hold E  -  Set the lid")
	end_story()
	assert_eq(prompt.get_put_down_text(), "")


func test_gives_way_to_a_friend_and_to_falling() -> void:
	give(LOCAL)
	EventBus.local_hold_target_changed.emit(TAKE)
	EventBus.local_revive_target_changed.emit(TEAMMATE)
	assert_eq([prompt.get_prompt_text(), prompt.get_put_down_text()], ["", ""])
	EventBus.local_revive_target_changed.emit(0)
	assert_ne(prompt.get_prompt_text(), "")
	put_down(LOCAL)
	assert_eq([prompt.get_prompt_text(), prompt.get_put_down_text()], ["", ""])


func test_a_thing_that_goes_takes_its_prompt_with_it() -> void:
	EventBus.local_hold_target_changed.emit(TAKE)
	yard.get_thing(TAKE).free()
	assert_eq(prompt.get_prompt_text(), "")
	assert_eq(prompt.get_share(), 0.0)
