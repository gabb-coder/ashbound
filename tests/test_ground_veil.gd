extends StreamingCase
## The darkness that hides ground which is not there yet.

const TICK: float = 1.0 / 60.0

var veil: GroundVeil


## Something that is to be drawn before the world is shown.
class StillMissing extends Node:
	var is_there: bool = false
	var asked_for: Vector3 = Vector3.INF

	func _init() -> void:
		add_to_group(SceneryView.READY_GROUP)

	func is_ready_round(world_position: Vector3) -> bool:
		asked_for = world_position
		return is_there


func before_each() -> void:
	super()
	veil = load("res://src/ui/ground_veil.tscn").instantiate()
	veil.set_process(false)


func after_each() -> void:
	veil.free()
	GameState.world_kind = GameState.WorldKind.FREE
	super()


func test_it_is_dark_until_there_is_ground_and_then_it_lifts() -> void:
	stream()
	add_child(veil)
	_run_veil()
	assert_true(veil.is_down(), "no player yet")
	GameState.set_player_position(LOCAL, on_ground(FAR))
	_run_veil()
	assert_true(veil.is_down(), "no ground yet")
	assert_eq(_darkness(), 1.0)
	assert_true(manager.is_covered, "so the ground is made faster")
	settle()
	_run_veil()
	assert_false(veil.is_down())
	assert_false(manager.is_covered)
	assert_between(_darkness(), 0.5, 0.999, "it lifts slowly")
	for frame: int in ceili(veil.lift_seconds / TICK):
		_run_veil()
	assert_eq(_darkness(), 0.0)
	assert_false(veil.get_node("Cover").visible, "costs nothing once gone")


func test_it_waits_for_what_stands_on_the_ground() -> void:
	var scenery: StillMissing = add_child_autofree(StillMissing.new())
	stream()
	add_child(veil)
	GameState.set_player_position(LOCAL, on_ground(FAR))
	settle()
	_run_veil()
	assert_true(veil.is_down(), "the ground is there, the scenery is not")
	assert_eq(scenery.asked_for, on_ground(FAR))
	scenery.is_there = true
	_run_veil()
	assert_false(veil.is_down())


func test_it_falls_at_once_when_the_player_is_put_down_far_off() -> void:
	_stand_on(FAR)
	GameState.set_player_position(LOCAL, on_ground(-FAR))
	_run_veil()
	assert_true(veil.is_down())
	assert_eq(_darkness(), 1.0)
	settle()
	_run_veil()
	assert_false(veil.is_down())


func test_it_stays_away_when_the_ground_there_is_ready() -> void:
	_stand_on(FAR)
	# As when the player comes back to life in the arena.
	manager.require(Vector3.ZERO)
	GameState.set_player_position(LOCAL, Vector3.ZERO)
	settle()
	_run_veil()
	assert_false(veil.is_down())


func test_walking_never_brings_it_back() -> void:
	_stand_on(FAR)
	GameState.set_player_position(LOCAL, on_ground(FAR, Vector2(20, 0)))
	_run_veil()
	assert_false(veil.is_down())


func test_a_moment_without_a_player_changes_nothing() -> void:
	_stand_on(FAR)
	GameState.clear_player_position(LOCAL)
	_run_veil()
	assert_false(veil.is_down())
	GameState.set_player_position(LOCAL, on_ground(FAR))
	_run_veil()
	assert_false(veil.is_down())


func test_another_world_hides_until_its_ground_is_there() -> void:
	_stand_on(FAR)
	GameState.ground_seed = SEED + 1
	EventBus.ground_seed_changed.emit(SEED + 1)
	assert_eq(_darkness(), 1.0, "before anything of it is seen")
	_run_veil()
	assert_true(veil.is_down())
	settle()
	_run_veil()
	assert_false(veil.is_down())


## The story's levelled places come and go with it on the same seed.
func test_another_kind_of_world_hides_until_its_ground_is_there() -> void:
	_stand_on(FAR)
	manager.story_sites = SiteLayout.new()
	manager.story_sites.world_seed = SEED
	GameState.world_kind = GameState.WorldKind.STORY
	assert_eq(_darkness(), 1.0, "before anything of it is seen")
	_run_veil()
	assert_true(veil.is_down())
	settle()
	_run_veil()
	assert_false(veil.is_down())


func test_a_new_chapter_hides_for_a_while_though_the_ground_is_there() -> void:
	_stand_on(FAR)
	EventBus.story_step_changed.emit(&"ch2", &"walk_out")
	assert_eq(_darkness(), 1.0, "in the frame the light changes in")
	var frames: int = 0
	while veil.is_down() and frames < 600:
		_run_veil()
		frames += 1
	assert_almost_eq(frames * TICK, 0.6, TICK * 2.0)
	for frame: int in 60:
		_run_veil()
	EventBus.story_step_changed.emit(&"ch2", &"fallen_man")
	_run_veil()
	assert_false(veil.is_down(), "a step of the same chapter hides nothing")


## The state is there before the scene is: its first new step is no new chapter.
func test_a_story_started_afresh_is_not_hidden_at_its_second_step() -> void:
	var before: StoryState = Story.state
	Story.state = StoryState.new_story(&"ch2")
	_stand_on(FAR)
	EventBus.story_step_changed.emit(&"ch2", &"fallen_man")
	Story.state = before
	assert_eq(_darkness(), 0.0)


func test_the_same_chapter_hides_again_in_the_next_story() -> void:
	_stand_on(FAR)
	EventBus.story_step_changed.emit(&"ch2", &"walk_out")
	EventBus.world_kind_changed.emit(GameState.WorldKind.FREE)
	for frame: int in 60:
		_run_veil()
	assert_false(veil.is_down())
	EventBus.world_kind_changed.emit(GameState.WorldKind.STORY)
	EventBus.story_step_changed.emit(&"ch2", &"walk_out")
	_run_veil()
	assert_true(veil.is_down())


func test_a_hitch_does_not_shorten_what_a_new_chapter_hides() -> void:
	_stand_on(FAR)
	EventBus.story_step_changed.emit(&"ch2", &"walk_out")
	veil._process(2.0)
	assert_true(veil.is_down())


func test_it_lifts_in_a_level_without_streamed_ground() -> void:
	add_child(veil)
	GameState.set_player_position(LOCAL, Vector3.ZERO)
	_run_veil()
	assert_false(veil.is_down())


func test_it_takes_no_clicks_and_lies_under_the_menus() -> void:
	add_child(veil)
	assert_eq(veil.get_node("Cover").mouse_filter, Control.MOUSE_FILTER_IGNORE)
	for path: String in ["res://src/ui/hud.tscn", "res://src/ui/lobby_menu.tscn"]:
		var menu: CanvasLayer = load(path).instantiate()
		assert_lt(veil.layer, menu.layer, path)
		menu.free()


func _stand_on(coord: Vector2i) -> void:
	stream()
	add_child(veil)
	GameState.set_player_position(LOCAL, on_ground(coord))
	settle()
	for frame: int in 60:
		_run_veil()
	assert_eq(_darkness(), 0.0)


func _run_veil() -> void:
	veil._process(TICK)


func _darkness() -> float:
	return veil.get_node("Cover").color.a
