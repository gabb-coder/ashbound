class_name PlayerHandsLink
extends Node
## Ties one Player to what its hands do in the story: holding E on things
## (Holdable) and carrying a lid, both as the host reports them
## (/root/Story). On every peer it draws the lid carried (CarryLook) and
## keeps the weapon out of the way meanwhile. It does nothing in free roam.
##
## On the player's own peer it also looks for what could be held from where
## they stand and look, for the HUD's prompt (local_hold_target_changed), and
## asks the host while interact is held on it. One press does one thing: once
## a hold is finished, or a lid put down, or a teammate revived, interact has
## to be let go before it does anything more here. A teammate to revive
## always comes before any thing.
##
## Created by Player._ready after its PlayerVitalsLink, which looks for that
## teammate, so that it runs after it on every tick.

@export var settings: HoldSettings = preload("res://src/story/default_hold_settings.tres")

var _player: Player
var _input: PlayerInput
var _head: CameraRig
var _vitals: PlayerVitalsLink
## Runs this peer's own player; null on other peers' players.
var _locomotion: PlayerLocomotion
## Runs another peer's player; null on this peer's own.
var _remote: PlayerRemote
var _look: CarryLook
## Finds what could be held; null on other peers' players.
var _search: HoldSearch
var _peer_id: int = 0
## The lid the host says this player carries, &"" for none.
var _carried: StringName = &""
## Whether the host says this player is at a hold.
var _at_hold: bool = false
## What the local player could hold, as last announced; &"" for nothing.
var _target: StringName = &""
## What the host was last asked to let the local player hold, &"" for none.
var _asked: StringName = &""
var _ask_again_in: float = 0.0
## How long interact has been down, s; 0 while it is up.
var _pressed_for: float = 0.0
## Whether this press has done what it can do.
var _press_spent: bool = false


## `locomotion` is set on this peer's own player and `remote` on another
## peer's; the other is null.
func _init(
	player: Player, input: PlayerInput, head: CameraRig, vitals: PlayerVitalsLink, look: CarryLook,
	locomotion: PlayerLocomotion, remote: PlayerRemote,
) -> void:
	name = &"HandsLink"
	_player = player
	_input = input
	_head = head
	_vitals = vitals
	_look = look
	_locomotion = locomotion
	_remote = remote
	if locomotion != null:
		_search = HoldSearch.new(player, settings)


func _ready() -> void:
	_peer_id = _player.get_multiplayer_authority()
	add_child(_look)
	EventBus.world_kind_changed.connect(_follow_world_kind.unbind(1))
	EventBus.story_hold_changed.connect(_on_story_hold_changed)
	_follow_world_kind()


func _exit_tree() -> void:
	_stop_asking()
	_announce(&"")


func _physics_process(delta: float) -> void:
	_carried = Story.carried_by(_peer_id)
	_at_hold = _is_at_hold()
	if _locomotion != null:
		_step_search(delta)
	_apply()


## False while the hands are at something, or have a lid in them: the weapon
## hangs, and can neither be fired nor loaded.
func allows_weapon() -> bool:
	return _carried == &"" and not _at_hold and _asked == &""


## What this peer's own player could hold from where they stand, &"" for
## nothing.
func get_target() -> StringName:
	return _target


func _follow_world_kind() -> void:
	set_physics_process(Story.is_active())
	if not Story.is_active():
		_carried = &""
		_at_hold = false
		_stop_asking()
		_announce(&"")
		_apply()


func _apply() -> void:
	_look.show_lid(_carried)
	if _remote != null:
		_remote.hands_full = not allows_weapon()
	if _locomotion != null:
		_locomotion.is_carrying = _carried != &""


func _is_at_hold() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"holdables"):
		var hold: StoryHold = Story.get_hold((node as Holdable).id)
		if hold != null and hold.peer_ids.has(_peer_id):
			return true
	return false


func _step_search(delta: float) -> void:
	var is_free: bool = (
		_vitals.get_condition() == PlayerCondition.Kind.ALIVE and _vitals.get_reach_target() == 0
	)
	var look: Vector3 = -_head.global_basis.z
	var thing: Holdable = null
	if is_free:
		thing = _search.find(_player.get_eye_position(), look, _asked)
	_announce(thing.id if thing != null else &"")
	if not _input.interact_held():
		_release(is_free)
		return
	var is_fresh: bool = _pressed_for == 0.0
	_pressed_for += delta
	if not is_free:
		_press_spent = true
	if is_fresh and _target == &"" and _carried != &"" and is_free:
		_put_down()
	_ask(&"" if _press_spent else _target, delta)


## Interact is up. A press as short as a tap was not meant to hold anything.
func _release(is_free: bool) -> void:
	var tapped: bool = _pressed_for > 0.0 and _pressed_for <= settings.tap_seconds
	var may_put_down: bool = tapped and is_free and not _press_spent and _carried != &""
	_stop_asking()
	if may_put_down:
		_put_down()
	_pressed_for = 0.0
	_press_spent = false


func _put_down() -> void:
	_press_spent = true
	Story.request_hold(Carry.PUT_DOWN, true)


## Asks the host for `id` once, and again now and then while it has not
## answered: it may have been asked too much at once to listen.
func _ask(id: StringName, delta: float) -> void:
	_ask_again_in -= delta
	var is_due: bool = _ask_again_in <= 0.0 and not _at_hold
	if id != _asked:
		_stop_asking()
	elif id == &"" or not is_due:
		return
	_asked = id
	_ask_again_in = settings.ask_again_seconds
	if id != &"":
		Story.request_hold(id, true)


func _stop_asking() -> void:
	if _asked != &"":
		Story.request_hold(_asked, false)
		_asked = &""


func _announce(id: StringName) -> void:
	if id != _target:
		_target = id
		EventBus.local_hold_target_changed.emit(id)


## The host forgets what those who finished something asked for. If it has
## this player at something they no longer ask for, it did not hear them let
## go: they say so again.
func _on_story_hold_changed(
	id: StringName, peer_ids: PackedInt32Array, _started_at: float, _ends_at: float,
	completed: bool,
) -> void:
	if _locomotion == null or not peer_ids.has(_peer_id):
		return
	if not completed and id != _asked:
		Story.request_hold(id, false)
	elif completed and id == _asked:
		_asked = &""
		_press_spent = true
