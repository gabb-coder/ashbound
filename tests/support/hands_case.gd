class_name HandsCase
extends VitalsLinkCase
## Shared by the tests of holding E and carrying, offline, where this peer is
## the host: the story under way, a HoldYard, and the real player scene.

var yard: HoldYard


func before_each() -> void:
	super()
	begin_story()
	yard = HoldYard.new()
	add_child_autofree(yard)


func after_each() -> void:
	for action: StringName in [&"move_forward", &"sprint", &"jump", &"crouch", &"reload", &"aim"]:
		Input.action_release(action)
	end_story()
	super()


## Goes through the same steps as a scene that starts with the story.
func begin_story() -> void:
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")


func end_story() -> void:
	Story._messages.live.forget()
	Story.state = StoryState.new()
	GameState.world_kind = GameState.WorldKind.FREE


## `peer_id` asks the host to hold `id`, or lets go of it.
func ask(peer_id: int, id: StringName, holding: bool = true) -> void:
	Story.hold_requested.emit(peer_id, id, holding)


## Has `peer_id` carry `lid`.
func give(peer_id: int, lid: StringName = &"lid.a") -> void:
	Story.set_carry(lid, peer_id, Vector3.ZERO, 0.0)


func press(action: StringName = &"interact") -> void:
	Input.action_press(action)


func release(action: StringName = &"interact") -> void:
	Input.action_release(action)


func holders(id: StringName) -> PackedInt32Array:
	var hold: StoryHold = Story.get_hold(id)
	return hold.peer_ids if hold != null else PackedInt32Array()
