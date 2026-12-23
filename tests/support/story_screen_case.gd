class_name StoryScreenCase
extends GutTest
## A HUD in the story, played alone, with the state set by hand: for what the
## story shows on the screen.

const HUD_SCENE: PackedScene = preload("res://src/ui/hud.tscn")

var hud: CanvasLayer
var parts: StoryParts


func before_each() -> void:
	GameState.menu_open = false
	EndCard.forget_leaving()
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")
	make_hud()


func after_each() -> void:
	if is_instance_valid(hud):
		hud.free()
	NetManager._is_client = false
	GameState.world_kind = GameState.WorldKind.FREE
	Story.state = StoryState.new()
	Story._messages.lines.forget()
	Story._messages.live.forget()
	Story.host_left_card = false
	GameState.menu_open = false
	EndCard.forget_leaving()


## As when a scene is put in place: the one before it is gone.
func make_hud() -> void:
	if is_instance_valid(hud):
		hud.free()
	hud = HUD_SCENE.instantiate()
	add_child(hud)
	parts = story_hud().get_parts()


func story_hud() -> StoryHud:
	return hud.get_node("Root/StoryHud")


## The host goes on to `step`, begun `seconds_ago`.
func go_to(step: StringName, changes: Dictionary = {}, seconds_ago: float = 0.0) -> void:
	var all: Dictionary = changes.duplicate()
	all[StepRunner.STEP] = step
	all[StepRunner.STEP_MOMENT] = NetManager.session_time() - seconds_ago
	Story.change(all)


func press_key(node: Node, key: Key, echo: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	event.echo = echo
	node.call(&"_input", event)
