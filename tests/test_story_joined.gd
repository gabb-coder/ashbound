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


func test_the_order_leads_to_a_lid_until_somebody_has_one() -> void:
	var hud: CanvasLayer = HUD_SCENE.instantiate()
	add_child_autofree(hud)
	var order: ObjectiveLine = hud.find_children("*", "ObjectiveLine", true, false)[0]
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	for lid: Array in [[&"lid.a", TWO], [&"lid.b", &"vent.five"]]:
		Story.set_carry(lid[0], 0, Vector3.ZERO, 0.0)
		Story.change({lid[1]: StoryState.LID_LIDDED, StringName(lid[1] + ".lid"): lid[0]})
	Story.change({&"step": &"lid_six"})
	await wait_process_frames(2)
	assert_eq(order.get_text(), "FETCH A LID FOR VENT SIX")
	var way: Vector3 = _level.get_place(&"sledge").global_position
	assert_almost_eq(float(order.get_distance()), Vector2(way.x, way.z).length(), 1.5, "the sledge")
	Story.set_carry(&"lid.c", 0, Vector3(20.0, 0.0, -21.0), 0.0)
	await wait_process_frames(2)
	assert_eq(order.get_distance(), 29, "the last lid, left in the yard")
	Story.set_carry(&"lid.c", ME, Vector3.ZERO, 0.0)
	await wait_process_frames(2)
	way = _level.get_place(&"vent.six").global_position
	assert_eq(order.get_text(), "TAKE THE LID TO VENT SIX")
	assert_eq(order.get_distance(), roundi(Vector2(way.x, way.z).length()))


func test_a_vent_says_why_nothing_can_be_done_there() -> void:
	var prompt: HudHoldPrompt = (
		load("res://src/ui/story/hold_prompt.tscn") as PackedScene).instantiate()
	add_child_autofree(prompt)
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	camera.position = _level.get_place(TWO).global_position + Vector3(0.0, 1.6, 1.5)
	camera.rotation.x = deg_to_rad(-40.0)
	camera.make_current()
	Story.change({&"step": &"lid_two"})
	await wait_process_frames(2)
	assert_eq(prompt.get_notice_text(), Vent.NEEDS_LID)
	Story.set_carry(&"lid.a", ME, Vector3.ZERO, 0.0)
	await wait_process_frames(2)
	assert_eq(prompt.get_notice_text(), "", "it can be set")
	Story.change({&"step": &"lid_five"})
	await wait_process_frames(2)
	assert_eq(prompt.get_notice_text(), Vent.NOT_YET)
	camera.position.z += 6.0
	await wait_process_frames(2)
	assert_eq(prompt.get_notice_text(), "", "from further off")


func _stand_at(place: StringName) -> void:
	var at: Vector3 = WorldOrigin.to_world(_level.get_place(place).global_position)
	GameState.set_player_position(ME, Vector3(at.x, 0.0, at.z + 0.8))
