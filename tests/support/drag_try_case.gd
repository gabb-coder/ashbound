class_name DragTryCase
extends GutTest
## Opens the drag try-out for a test and plays it: hurried, so that a test can
## wait for it.

const SCENE: PackedScene = preload("res://src/tryout/drag_try.tscn")
const HAUL: HaulSettings = preload("res://src/tryout/default_haul.tres")

var drag_try: DragTry


func after_each() -> void:
	for action: StringName in [&"sprint", &"move_forward", &"jump", &"fire", &"crouch"]:
		Input.action_release(action)
	if is_instance_valid(drag_try):
		drag_try.free()
	GameState.menu_open = false
	TryOut.forget()


func open(tuning: HaulSettings = null) -> void:
	drag_try = SCENE.instantiate()
	if tuning != null:
		drag_try.settings = tuning
	add_child(drag_try)


## So quick that a test can wait for it.
func hurried() -> HaulSettings:
	var tuning: HaulSettings = HAUL.duplicate()
	tuning.first_seen = 9.0
	tuning.watch_seconds = 0.05
	tuning.after_howl_seconds = 0.05
	tuning.circle_at_least = 0.05
	tuning.stare_after = 0.05
	tuning.stare_seconds = 0.05
	tuning.still_seconds = 0.2
	tuning.close_speed = 6.0
	tuning.last_speed = 4.0
	tuning.breath_seconds = 0.1
	tuning.held_until = 0.2
	return tuning


func wait_for(phase: Hauler.Phase, seconds: float) -> void:
	await wait_until(func() -> bool: return drag_try.hauler.phase == phase, seconds)
	assert_eq(
		Hauler.Phase.find_key(drag_try.hauler.phase), Hauler.Phase.find_key(phase)
	)


func has_grip() -> bool:
	return drag_try.hauler.haul() != null and drag_try.hauler.haul().has_grip


## Until its jaws have closed on you.
func be_gripped() -> void:
	await wait_until(has_grip, 10.0)
	assert_true(has_grip(), "it has you")
