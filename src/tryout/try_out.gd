class_name TryOut
extends RefCounted
## The way into the drag try-out and out of it again. Only a preview build
## offers it: tools/web/build.sh leaves this whole folder out of every other
## one, and gives a preview the feature tag asked for here. Whoever offers it
## must therefore look for this file by its path, and not by its class name.
##
## Solo only: it replaces the running main scene.

const PREVIEW_FEATURE: String = "preview"
const PATH: String = "res://src/tryout/drag_try.tscn"
const BUTTON_TEXT: String = "TRY-OUT: THE DRAG"
const BUTTON_NAME: StringName = &"DragTryOut"


static func is_offered() -> bool:
	return OS.has_feature(PREVIEW_FEATURE) and ResourceLoader.exists(PATH)


## Adds the button to `container`, a menu's column of buttons, in a preview
## build. Returns it, or null when there is none to offer. `may_leave` is
## asked with the button on every press whether what is being played may end.
static func offer_in(container: Control, may_leave: Callable) -> Button:
	return add_button(container, may_leave) if is_offered() else null


static func add_button(container: Control, may_leave: Callable) -> Button:
	var button: Button = Button.new()
	button.name = BUTTON_NAME
	button.text = BUTTON_TEXT
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(func() -> void:
		if may_leave.call(button):
			enter(button.get_tree())
	)
	container.add_child(button)
	return button


## Puts the try-out in place of the game at the end of this frame, and ends
## the story if one is on. Refused, with false, during a session.
static func enter(tree: SceneTree) -> bool:
	return _change_scene(tree, PATH)


## Back to the game and its menu.
static func leave(tree: SceneTree) -> bool:
	return _change_scene(tree, StoryLauncher.MAIN_SCENE)


static func _change_scene(tree: SceneTree, path: String) -> bool:
	if NetManager.is_online():
		return false
	_swap.call_deferred(tree, path)
	return true


static func _swap(tree: SceneTree, path: String) -> void:
	# A session that has begun meanwhile must not lose its scene.
	if NetManager.is_online():
		return
	var old: Node = tree.get_first_node_in_group(StoryLauncher.MAIN_GROUP)
	if old == null:
		old = tree.current_scene
	# Loaded before the old one goes, which would let go of all they share.
	var scene: PackedScene = load(path)
	if old != null:
		old.get_parent().remove_child(old)
		old.free()
	forget()
	var fresh: Node = scene.instantiate()
	tree.root.add_child(fresh)
	tree.current_scene = fresh


## Leaves nothing of one scene in the singletons for the next.
static func forget() -> void:
	Story.forget()
	WorldOrigin.reset()
	Combat.rounds.clear()
	GameState.clear_player_positions()
	Combat.player_health.reset()
