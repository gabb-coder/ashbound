class_name StoryLauncher
extends RefCounted
## Puts a fresh main scene in place of the one that is running, at the same
## place in the tree and by the same name: how a story starts, goes on from
## a saved state, or gives way to free roam. Not reload_current_scene():
## Main need not be the current scene, and drones are known by their paths.

## The group main.tscn's root is in.
const MAIN_GROUP: StringName = &"main_level"
const MAIN_SCENE: String = "res://src/main.tscn"

var _is_busy: bool = false


## Whether a change of scene is about to happen.
func is_busy() -> bool:
	return _is_busy


## Replaces Main at the end of this frame, so that something inside it may
## ask for this. With the old one gone and the new one not made, everyone is
## at full health at the world's middle, and `prepare` is called to set what
## the new one finds; `done` is called once it is in the tree. Returns false,
## and does nothing, without a Main or while already at it.
func replace_main(tree: SceneTree, prepare: Callable, done: Callable) -> bool:
	if _is_busy or tree.get_first_node_in_group(MAIN_GROUP) == null:
		return false
	_is_busy = true
	_replace.call_deferred(tree, prepare, done)
	return true


func _replace(tree: SceneTree, prepare: Callable, done: Callable) -> void:
	_is_busy = false
	var old: Node = tree.get_first_node_in_group(MAIN_GROUP)
	# A session that has begun meanwhile must not lose its scene.
	if old == null or NetManager.is_online():
		return
	# Loaded before the old one goes, which would let go of all they share.
	var scene: PackedScene = load(MAIN_SCENE)
	var parent: Node = old.get_parent()
	var index: int = old.get_index()
	var old_name: StringName = old.name
	var was_current: bool = tree.current_scene == old
	parent.remove_child(old)
	old.free()
	WorldOrigin.reset()
	Combat.rounds.clear()
	GameState.clear_player_positions()
	Combat.player_health.reset()
	prepare.call()
	var main: Node = scene.instantiate()
	main.name = old_name
	parent.add_child(main)
	parent.move_child(main, index)
	if was_current:
		tree.current_scene = main
	done.call()
