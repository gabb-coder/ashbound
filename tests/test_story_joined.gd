extends GutTest
## That the parts of Chapter 1 have been put together: the story's level
## with its animals, its judge of holds and its director, and with them the
## real lids, vents and sledge. Each part has its own tests.

const SANDBOX_SCENE: PackedScene = preload("res://src/world/sandbox.tscn")
const HUD_SCENE: PackedScene = preload("res://src/ui/hud.tscn")
const ME: int = NetManager.HOST_PEER_ID
const TWO: StringName = &"vent.two"
## More than any hold but packing takes, s.
const A_MOMENT: float = 2.2

var _level: StoryLevel


func before_each() -> void:
	WorldOrigin.reset()
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")
	var yard: Node3D = SANDBOX_SCENE.instantiate()
	add_child_autofree(yard)
	_level = (yard.get_node("StoryLevelLoader") as StoryLevelLoader).get_level()


func after_each() -> void:
	Story._messages.live.forget()
	Story._messages.lines.forget()
	Story.state = StoryState.new()
	GameState.clear_player_positions()
	GameState.world_kind = GameState.WorldKind.FREE
	WorldOrigin.reset()


func test_the_level_has_all_its_parts() -> void:
	assert_true(_level.get_node("Packs") is StoryPacks)
	assert_true(_level.get_node("HoldJudge") is HoldJudge)
	assert_true(_level.get_node("Director") is StoryDirector)


func test_the_screen_says_what_can_be_held() -> void:
	var hud: CanvasLayer = HUD_SCENE.instantiate()
	add_child_autofree(hud)
	assert_eq(hud.find_children("*", "HudHoldPrompt", true, false).size(), 1)
	GameState.world_kind = GameState.WorldKind.FREE
	await wait_process_frames(2)
	assert_eq(hud.find_children("*", "HudHoldPrompt", true, false).size(), 0, "none in free roam")


func test_a_lid_goes_from_the_sledge_to_its_vent_and_is_packed() -> void:
	Story.change({&"step": &"lid_two"})
	_stand_at(&"sledge")
	Story.hold_requested.emit(ME, &"take.lid.a", true)
	await wait_seconds(A_MOMENT)
	assert_eq(Story.carried_by(ME), &"lid.a")
	Story.hold_requested.emit(ME, &"set.vent.two", true)
	await wait_seconds(A_MOMENT)
	assert_eq(Story.state.flag(TWO), StoryState.LID_OPEN, "too far away")
	_stand_at(TWO)
	await wait_seconds(A_MOMENT)
	assert_eq(Story.state.flag(TWO), StoryState.LID_SET)
	assert_eq(Story.carried_by(ME), &"")
	Story.hold_requested.emit(ME, &"pack.vent.two", true)
	await wait_seconds(A_MOMENT)
	Story.hold_requested.emit(ME, &"pack.vent.two", false)
	assert_between(float(Story.state.get_value(&"vent.two.packed", 0.0)), 0.1, 0.3)


func _stand_at(place: StringName) -> void:
	var at: Vector3 = WorldOrigin.to_world(_level.get_place(place).global_position)
	GameState.set_player_position(ME, Vector3(at.x, 0.0, at.z + 0.8))
