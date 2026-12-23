class_name HoldJudge
extends Node
## Answers what players ask to hold E on (Story.hold_requested), and on every
## peer tells a Holdable that a hold on it is finished. A child of the
## story's level.
##
## Only the host judges. A player who asks goes on wanting it until they let
## go, so one who is refused, being a step too far away or one too many, is
## taken up as soon as they may be. Whoever is at a thing has to stay near,
## up and with their hands free for it. Time counts for each of them
## (HoldWork); what is done of a hold that ends early is handed back to the
## Holdable.

@export var settings: HoldSettings = preload("res://src/story/default_hold_settings.tres")

## What each player asks to hold, by peer id, in the order they asked.
var _wanted: Dictionary[int, StringName] = {}
## The holds under way.
var _works: Dictionary[StringName, HoldWork] = {}
## The players' own (player.tscn), for how high their eyes may be.
var _movement: PlayerMovementSettings = preload("res://src/player/default_movement_settings.tres")


func _ready() -> void:
	Story.hold_requested.connect(_on_hold_requested)
	EventBus.story_hold_changed.connect(_on_story_hold_changed)
	EventBus.player_left.connect(_forget)
	EventBus.player_downed.connect(_forget)
	EventBus.revive_progress_changed.connect(_on_revive_progress_changed)


func _physics_process(_delta: float) -> void:
	if _judges():
		review(NetManager.session_time())


## Host only: brings every hold up to `now`, session s: who is at it, and
## whether it is finished. Called every physics tick.
func review(now: float) -> void:
	var ids: Array[StringName] = _works.keys()
	for id: StringName in _wanted.values():
		if not ids.has(id):
			ids.append(id)
	for id: StringName in ids:
		_review_one(id, now)


## Host only: player `peer_id` puts down the lid they carry, if any.
func put_down(peer_id: int) -> void:
	var lid_id: StringName = Story.carried_by(peer_id)
	if lid_id == &"" or not GameState.has_player_position(peer_id):
		return
	_forget(peer_id)
	var yaw: float = _yaw_of(peer_id, Story.get_carry(lid_id).yaw)
	var space: PhysicsDirectSpaceState3D = get_viewport().find_world_3d().direct_space_state
	var feet: Vector3 = WorldOrigin.to_local(GameState.get_player_position(peer_id))
	var place: Vector3 = Carry.put_down_place(space, feet, yaw, settings)
	Story.set_carry(lid_id, 0, WorldOrigin.to_world(place), yaw)


## Not once it is being taken away: players who go with the same scene still
## let go of what they held.
func _judges() -> bool:
	return is_inside_tree() and Story.is_active() and Story.is_host()


func _on_hold_requested(peer_id: int, id: StringName, holding: bool) -> void:
	if not _judges():
		return
	if id == Carry.PUT_DOWN:
		if holding and _may_act(peer_id):
			put_down(peer_id)
		return
	if holding:
		_wanted[peer_id] = id
	elif _wanted.get(peer_id, &"") == id:
		_wanted.erase(peer_id)
	review(NetManager.session_time())


func _review_one(id: StringName, now: float) -> void:
	var thing: Holdable = Carry.find(get_tree(), id)
	var work: HoldWork = _works.get(id)
	var before: PackedInt32Array = work.peer_ids if work != null else PackedInt32Array()
	var staying: PackedInt32Array = []
	for peer_id: int in before:
		if _may_hold(peer_id, id, thing):
			staying.append(peer_id)
	if work != null and not staying.is_empty() and work.is_done(now):
		_finish(id, work, staying)
		return
	for peer_id: int in _wanted:
		var has_room: bool = thing != null and staying.size() < thing.most_holders
		if has_room and not staying.has(peer_id) and _may_hold(peer_id, id, thing):
			staying.append(peer_id)
	if staying != before:
		_change(id, thing, work, staying, now)


## Player `peer_ids` are at `thing` from `now` on; nobody ends the hold.
func _change(
	id: StringName, thing: Holdable, work: HoldWork, peer_ids: PackedInt32Array, now: float
) -> void:
	if work == null:
		work = HoldWork.new(thing.seconds, thing.progress.call(), now)
		_works[id] = work
	elif thing != null:
		thing.keep_progress.call(work.share_at(now))
	work.set_peers(peer_ids, now)
	if peer_ids.is_empty():
		_works.erase(id)
		Story.set_hold(id, peer_ids, 0.0, 0.0, false)
	else:
		Story.set_hold(id, peer_ids, work.started_at(), work.ends_at(), false)


## Those who finished it have to press E again for anything more.
func _finish(id: StringName, work: HoldWork, peer_ids: PackedInt32Array) -> void:
	_works.erase(id)
	for peer_id: int in peer_ids:
		_wanted.erase(peer_id)
	Story.set_hold(id, peer_ids, work.started_at(), work.ends_at(), true)


func _may_hold(peer_id: int, id: StringName, thing: Holdable) -> bool:
	return (
		thing != null and _wanted.get(peer_id, &"") == id and _may_act(peer_id)
		and Carry.hands_allow(peer_id, id) and _is_near(peer_id, thing)
		and thing.is_open_to.call(peer_id)
	)


## Whether the player is up, and not busy with someone who is not.
func _may_act(peer_id: int) -> bool:
	var health: PlayerHealth = Combat.player_health
	return (
		health.get_condition(peer_id) == PlayerCondition.Kind.ALIVE
		and health.revive_target_of(peer_id) == 0
	)


## From wherever between crouching and standing the player's eyes are.
func _is_near(peer_id: int, thing: Holdable) -> bool:
	if not GameState.has_player_position(peer_id):
		return false
	var feet: Vector3 = GameState.get_player_position(peer_id)
	var at: Vector3 = WorldOrigin.to_world(thing.global_position)
	var eyes: Vector3 = Geometry3D.get_closest_point_to_segment(
		at,
		feet + Vector3.UP * _movement.crouch_eye_height,
		feet + Vector3.UP * _movement.stand_eye_height,
	)
	return eyes.distance_to(at) <= thing.reach + settings.reach_margin


func _yaw_of(peer_id: int, otherwise: float) -> float:
	for node: Node in get_tree().get_nodes_in_group(Player.GROUP):
		if node.get_multiplayer_authority() == peer_id:
			return (node as Player).get_yaw()
	return otherwise


## Someone who leaves or falls: Story has already dropped what they carried.
func _forget(peer_id: int) -> void:
	_wanted.erase(peer_id)
	if _judges():
		review(NetManager.session_time())


## Nobody revives with a lid in their hands.
func _on_revive_progress_changed(
	_target_peer_id: int, reviver_peer_id: int, _started_at: float, _ends_at: float
) -> void:
	if reviver_peer_id != 0 and _judges():
		put_down(reviver_peer_id)


func _on_story_hold_changed(
	id: StringName, peer_ids: PackedInt32Array, _started_at: float, _ends_at: float,
	completed: bool,
) -> void:
	var thing: Holdable = Carry.find(get_tree(), id) if completed and is_inside_tree() else null
	if thing != null:
		thing.completed.emit(peer_ids)
